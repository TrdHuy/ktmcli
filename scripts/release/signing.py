"""Sign an Android package with the Synclab service. The private key never leaves that service."""
import json
import os
import time
import urllib.error
import urllib.request
import uuid
import zipfile

ATTEMPTS = 3
TYPES = {"apk": "application/vnd.android.package-archive", "aab": "application/octet-stream"}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    """A redirect would hand the API key and the package to another host."""
    def redirect_request(self, *args):
        return None


def form(fields, kind, name, data):
    boundary = uuid.uuid4().hex
    parts = [f'--{boundary}\r\nContent-Disposition: form-data; name="{key}"\r\n\r\n{value}\r\n'.encode()
             for key, value in fields.items()]
    parts += [f'--{boundary}\r\nContent-Disposition: form-data; name="{kind}"; filename="{name}"\r\n'
              f"Content-Type: {TYPES[kind]}\r\n\r\n".encode(), data, f"\r\n--{boundary}--\r\n".encode()]
    return b"".join(parts), "multipart/form-data; boundary=" + boundary


def entries(path):
    with zipfile.ZipFile(path) as package:
        return {item.filename: item.CRC for item in package.infolist()
                if not item.filename.startswith("META-INF/")}


def sign(source, target, url, profile, metadata, key, wait=10):
    """Write the signed copy of source to target. Retry only when the service could not answer.

    The service replaces the signature of an APK. It only accepts an AAB without one.
    """
    if not url.startswith("https://"):
        raise ValueError("The signing service must use https")
    kind = source.suffix[1:]
    body, content_type = form({"profile": profile, "metadata": json.dumps(metadata)}, kind, source.name, source.read_bytes())
    request = urllib.request.Request(url.rstrip("/") + "/v1/sign/android/" + kind, body, {
        "X-Synclab-Api-Key": key, "Content-Type": content_type, "Accept": TYPES[kind], "User-Agent": "Synclab-CICD/1.0"})
    opener = urllib.request.build_opener(NoRedirect)
    for attempt in range(1, ATTEMPTS + 1):
        try:
            with opener.open(request, timeout=300) as response:
                target.write_bytes(response.read())
            break
        except urllib.error.HTTPError as error:
            reason, retry = f"HTTP {error.code}", error.code >= 500
        except OSError as error:
            reason, retry = type(error).__name__, True
        if not retry or attempt == ATTEMPTS:
            raise ValueError(f"The signing service refused the package: {reason}")
        print(f"Signing attempt {attempt} failed: {reason}", flush=True)
        time.sleep(wait * attempt)
    if entries(target) != entries(source):
        raise ValueError("The signed package does not match the one that was built")


def api_key(profile):
    key = os.environ.get("SYNCLAB_SIGNING_API_KEY_" + profile.upper())
    if not key:
        raise ValueError("The signing service API key is missing")
    return key
