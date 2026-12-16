"""Run the pinned window and completion callback in a temporary .NET project."""

from config_paths import xml_path
from inputs import read


def stage_tiles(folder):
    def source(name):
        path = f"Assets/Scripts/FSPlay/KiemVu/Control/Component/Map/{name}.cs"
        return read("Client", path).decode("utf-8-sig")

    (folder / "maps.xml").write_bytes(read("Client", xml_path("XML_MAP_FILE")))
    fields = source("Map")
    actions = source("Map_Action")
    loader = source("Map_Load")
    size = fields.index("private readonly Vector2Int DynamicViewCellSize")
    follow = actions.index("private void DoFollowLeaderLogic(")
    load = loader.index("this.ReportProgress?.Invoke(20,")
    (folder / "Window.cs").write_text(
        "using System; partial class Probe {\n"
        + fields[size:fields.index(";", size) + 1] + "\n"
        + actions[follow:actions.index("\n        }", follow) + 10] + "\n"
        + "void Initialize() {\n"
        + loader[load:loader.index("while (totalLoadedPart", load)] + "\n}}\n"
    )
