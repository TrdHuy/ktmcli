# Số đo tablet

SM-X236B · Mali-G615 MC2 · Godot 4.7.2-stable (official) · 156 case dùng được, 8 dòng đã loại.

Phần trăm là thay đổi so với baseline, dấu trừ là giảm. ± là nửa khoảng cách giữa giá trị lớn nhất và nhỏ nhất.

## Case đã loại và chưa đo lại

| Case | Lý do |
|---|---:|
| Xếp chặt + ASTC, vẽ lưới · 200 · FreeNormalStand | đọc nhầm log cũ của case Tx 50 mixed |
| Baseline · 100 · Trộn clip và hướng | đọc nhầm log cũ của case Tx 50 mixed |
| Baseline · 200 · Trộn clip và hướng | đọc nhầm log cũ của case S 100 idle |

## FPS

Cảnh trống: 90,7.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| FreeNormalStand · 10 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| FreeNormalStand · 50 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| FreeNormalStand · 100 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| FreeNormalStand · 200 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| DartThrow · 10 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| DartThrow · 50 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| DartThrow · 100 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| DartThrow · 200 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | 90,7 ±0,0 |
| Trộn clip và hướng · 10 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | 90,7 ±0,0 |
| Trộn clip và hướng · 50 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | không đo | không đo | 90,7 ±0,0 |
| Trộn clip và hướng · 100 | không đo | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 |
| Trộn clip và hướng · 200 | không đo | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 | 90,7 ±0,0 |
| Trộn clip và hướng · 500 | 54,2 ±0,0 | 65,9 ±0,1 | 65,1 ±0,2 | 90,7 ±0,0 | không đo | không đo | 90,7 ±0,0 |

## Frame time p50, ms

Cảnh trống: 11,10.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 11,07 ±0,01 | 11,06 ±0,01 | 11,06 ±0,01 | 11,06 ±0,01 | không đo | không đo | không đo |
| FreeNormalStand · 10 | 11,06 ±0,00 | 11,07 ±0,01 | 11,07 ±0,01 | 11,06 ±0,01 | không đo | không đo | không đo |
| FreeNormalStand · 50 | 11,03 ±0,00 | 11,05 ±0,01 | 11,04 ±0,01 | 11,06 ±0,01 | không đo | không đo | không đo |
| FreeNormalStand · 100 | 11,03 ±0,00 | 11,02 ±0,01 | 11,01 ±0,00 | 11,04 ±0,01 | không đo | không đo | không đo |
| FreeNormalStand · 200 | 11,01 ±0,00 | 10,99 ±0,01 | 11,01 ±0,00 | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 11,06 ±0,01 | 11,06 ±0,00 | 11,05 ±0,01 | 11,06 ±0,00 | không đo | không đo | không đo |
| DartThrow · 10 | 11,07 ±0,01 | 11,07 ±0,01 | 11,08 ±0,01 | 11,06 ±0,00 | không đo | không đo | không đo |
| DartThrow · 50 | 11,03 ±0,00 | 11,05 ±0,01 | 11,04 ±0,01 | 11,05 ±0,02 | không đo | không đo | không đo |
| DartThrow · 100 | 11,03 ±0,00 | 10,99 ±0,00 | 11,03 ±0,00 | 11,04 ±0,00 | không đo | không đo | không đo |
| DartThrow · 200 | 11,02 ±0,00 | 11,00 ±0,01 | 11,00 ±0,01 | 11,04 ±0,01 | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 11,05 ±0,00 | 11,05 ±0,00 | 11,06 ±0,01 | 11,05 ±0,01 | không đo | không đo | 11,06 ±0,01 |
| Trộn clip và hướng · 10 | 11,06 ±0,01 | 11,04 ±0,00 | 11,08 ±0,01 | 11,08 ±0,01 | không đo | không đo | 11,04 ±0,00 |
| Trộn clip và hướng · 50 | 11,01 ±0,01 | 11,05 ±0,01 | 11,06 ±0,01 | 11,06 ±0,00 | không đo | không đo | 11,05 ±0,00 |
| Trộn clip và hướng · 100 | không đo | 11,02 ±0,01 | 11,02 ±0,02 | 11,03 ±0,00 | 11,03 ±0,00 | 11,01 ±0,01 | 11,01 ±0,00 |
| Trộn clip và hướng · 200 | không đo | 11,01 ±0,01 | 11,01 ±0,00 | 11,04 ±0,01 | 11,05 ±0,01 | 11,04 ±0,01 | 11,03 ±0,01 |
| Trộn clip và hướng · 500 | 18,43 ±0,02 | 15,17 ±0,01 | 15,30 ±0,03 | 11,01 ±0,00 | không đo | không đo | 11,02 ±0,00 |

## Frame time p95, ms

Cảnh trống: 12,23.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 12,37 ±0,06 | 12,21 ±0,05 (−1%) | 12,32 ±0,04 (0%) | 12,27 ±0,02 (−1%) | không đo | không đo | không đo |
| FreeNormalStand · 10 | 12,24 ±0,06 | 12,30 ±0,03 (0%) | 12,28 ±0,02 (0%) | 12,26 ±0,04 (0%) | không đo | không đo | không đo |
| FreeNormalStand · 50 | 12,85 ±0,04 | 12,76 ±0,03 (−1%) | 12,54 ±0,01 (−2%) | 12,36 ±0,06 (−4%) | không đo | không đo | không đo |
| FreeNormalStand · 100 | 12,18 ±0,07 | 12,43 ±0,01 (+2%) | 12,55 ±0,05 (+3%) | 12,69 ±0,04 (+4%) | không đo | không đo | không đo |
| FreeNormalStand · 200 | 12,20 ±0,07 | 12,53 ±0,09 (+3%) | 12,34 ±0,05 (+1%) | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 12,27 ±0,02 | 12,28 ±0,02 (0%) | 12,37 ±0,03 (+1%) | 12,23 ±0,03 (0%) | không đo | không đo | không đo |
| DartThrow · 10 | 12,25 ±0,02 | 12,35 ±0,03 (+1%) | 12,31 ±0,01 (0%) | 12,25 ±0,03 (0%) | không đo | không đo | không đo |
| DartThrow · 50 | 12,76 ±0,03 | 12,86 ±0,05 (+1%) | 12,52 ±0,02 (−2%) | 12,42 ±0,06 (−3%) | không đo | không đo | không đo |
| DartThrow · 100 | 12,29 ±0,04 | 12,23 ±0,03 (0%) | 12,54 ±0,04 (+2%) | 12,75 ±0,03 (+4%) | không đo | không đo | không đo |
| DartThrow · 200 | 12,03 ±0,06 | 12,28 ±0,00 (+2%) | 12,33 ±0,06 (+2%) | 12,37 ±0,00 (+3%) | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 12,13 ±0,01 | 12,20 ±0,02 (+1%) | 12,36 ±0,08 (+2%) | 12,04 ±0,06 (−1%) | không đo | không đo | 12,26 ±0,01 (+1%) |
| Trộn clip và hướng · 10 | 12,42 ±0,04 | 12,20 ±0,04 (−2%) | 12,29 ±0,01 (−1%) | 12,33 ±0,00 (−1%) | không đo | không đo | 12,15 ±0,00 (−2%) |
| Trộn clip và hướng · 50 | 12,89 ±0,05 | 12,56 ±0,02 (−3%) | 12,54 ±0,03 (−3%) | 12,37 ±0,08 (−4%) | không đo | không đo | 12,43 ±0,05 (−4%) |
| Trộn clip và hướng · 100 | không đo | 12,42 ±0,02 | 12,33 ±0,03 | 12,82 ±0,02 | 12,44 ±0,01 | 12,65 ±0,11 | 12,41 ±0,03 |
| Trộn clip và hướng · 200 | không đo | 12,38 ±0,07 | 12,09 ±0,03 | 12,50 ±0,01 | 12,52 ±0,06 | 12,41 ±0,05 | 12,64 ±0,11 |
| Trộn clip và hướng · 500 | 18,86 ±0,03 | 15,54 ±0,02 (−18%) | 15,95 ±0,10 (−15%) | 12,05 ±0,10 (−36%) | không đo | không đo | 12,42 ±0,06 (−34%) |

## Frame time p99, ms

Cảnh trống: 12,96.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 13,19 ±0,09 | 12,94 ±0,18 | 13,31 ±0,15 | 12,99 ±0,05 | không đo | không đo | không đo |
| FreeNormalStand · 10 | 13,03 ±0,08 | 13,26 ±0,20 | 12,99 ±0,05 | 12,99 ±0,16 | không đo | không đo | không đo |
| FreeNormalStand · 50 | 13,92 ±0,08 | 13,71 ±0,11 | 13,31 ±0,04 | 12,99 ±0,14 | không đo | không đo | không đo |
| FreeNormalStand · 100 | 13,08 ±0,20 | 13,68 ±0,11 | 13,86 ±0,16 | 13,64 ±0,16 | không đo | không đo | không đo |
| FreeNormalStand · 200 | 13,11 ±0,04 | 13,85 ±0,17 | 13,46 ±0,05 | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 13,28 ±0,16 | 12,94 ±0,03 | 13,23 ±0,08 | 13,04 ±0,13 | không đo | không đo | không đo |
| DartThrow · 10 | 13,07 ±0,07 | 13,13 ±0,10 | 13,23 ±0,10 | 13,10 ±0,13 | không đo | không đo | không đo |
| DartThrow · 50 | 13,81 ±0,03 | 13,76 ±0,10 | 13,24 ±0,08 | 13,28 ±0,12 | không đo | không đo | không đo |
| DartThrow · 100 | 13,60 ±0,16 | 13,14 ±0,01 | 13,30 ±0,02 | 13,70 ±0,05 | không đo | không đo | không đo |
| DartThrow · 200 | 13,12 ±0,02 | 12,92 ±0,06 | 13,41 ±0,13 | 13,50 ±0,14 | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 12,92 ±0,25 | 12,91 ±0,04 | 13,17 ±0,24 | 12,69 ±0,23 | không đo | không đo | 13,01 ±0,10 |
| Trộn clip và hướng · 10 | 13,37 ±0,11 | 12,94 ±0,03 | 13,04 ±0,17 | 12,98 ±0,08 | không đo | không đo | 12,80 ±0,12 |
| Trộn clip và hướng · 50 | 13,76 ±0,09 | 13,17 ±0,04 | 13,04 ±0,04 | 13,25 ±0,16 | không đo | không đo | 13,03 ±0,14 |
| Trộn clip và hướng · 100 | không đo | 13,58 ±0,06 | 13,21 ±0,10 | 13,81 ±0,05 | 13,05 ±0,06 | 13,76 ±0,19 | 13,33 ±0,06 |
| Trộn clip và hướng · 200 | không đo | 13,33 ±0,13 | 12,79 ±0,10 | 13,15 ±0,06 | 13,18 ±0,04 | 13,40 ±0,07 | 13,87 ±0,18 |
| Trộn clip và hướng · 500 | 19,34 ±0,06 | 15,73 ±0,03 | 16,66 ±0,50 | 13,26 ±0,04 | không đo | không đo | 13,62 ±0,04 |

## CPU đo được mỗi khung: script + gọi vẽ, ms

Cảnh trống: không đo.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 0,66 ±0,01 | 0,63 ±0,01 (−6%) | 0,62 ±0,00 (−6%) | 0,55 ±0,00 (−17%) | không đo | không đo | không đo |
| FreeNormalStand · 10 | 0,93 ±0,01 | 0,77 ±0,00 (−17%) | 0,80 ±0,00 (−14%) | 0,74 ±0,01 (−20%) | không đo | không đo | không đo |
| FreeNormalStand · 50 | 1,33 ±0,00 | 0,84 ±0,00 (−37%) | 0,84 ±0,00 (−37%) | 1,23 ±0,01 (−8%) | không đo | không đo | không đo |
| FreeNormalStand · 100 | 1,75 ±0,01 | 1,00 ±0,00 (−43%) | 0,99 ±0,00 (−44%) | 1,49 ±0,01 (−15%) | không đo | không đo | không đo |
| FreeNormalStand · 200 | 2,52 ±0,00 | 1,30 ±0,00 (−48%) | 1,29 ±0,00 (−49%) | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 0,66 ±0,00 | 0,63 ±0,01 (−5%) | 0,62 ±0,01 (−6%) | 0,56 ±0,01 (−15%) | không đo | không đo | không đo |
| DartThrow · 10 | 0,95 ±0,00 | 0,76 ±0,01 (−20%) | 0,77 ±0,00 (−19%) | 0,74 ±0,01 (−22%) | không đo | không đo | không đo |
| DartThrow · 50 | 1,37 ±0,00 | 0,84 ±0,00 (−39%) | 0,85 ±0,00 (−38%) | 1,23 ±0,00 (−11%) | không đo | không đo | không đo |
| DartThrow · 100 | 1,79 ±0,00 | 1,05 ±0,00 (−41%) | 1,03 ±0,00 (−42%) | 1,41 ±0,00 (−21%) | không đo | không đo | không đo |
| DartThrow · 200 | 2,53 ±0,00 | 1,28 ±0,00 (−49%) | 1,29 ±0,00 (−49%) | 1,85 ±0,01 (−27%) | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 0,61 ±0,00 | 0,62 ±0,00 (+2%) | 0,61 ±0,00 (0%) | 0,53 ±0,00 (−13%) | không đo | không đo | 0,56 ±0,00 (−9%) |
| Trộn clip và hướng · 10 | 0,91 ±0,01 | 0,76 ±0,00 (−17%) | 0,78 ±0,00 (−15%) | 0,77 ±0,00 (−15%) | không đo | không đo | 0,75 ±0,00 (−17%) |
| Trộn clip và hướng · 50 | 1,39 ±0,00 | 0,86 ±0,00 (−38%) | 0,86 ±0,00 (−38%) | 1,23 ±0,00 (−11%) | không đo | không đo | 1,26 ±0,00 (−9%) |
| Trộn clip và hướng · 100 | không đo | 1,00 ±0,00 | 0,99 ±0,00 | 1,57 ±0,00 | 1,53 ±0,00 | 1,53 ±0,00 | 1,52 ±0,00 |
| Trộn clip và hướng · 200 | không đo | 1,28 ±0,00 | 1,27 ±0,00 | 1,98 ±0,00 | 2,00 ±0,00 | 2,00 ±0,00 | 1,99 ±0,00 |
| Trộn clip và hướng · 500 | 5,59 ±0,00 | 2,37 ±0,00 (−58%) | 2,40 ±0,00 (−57%) | 2,89 ±0,00 (−48%) | không đo | không đo | 3,08 ±0,00 (−45%) |

## Lệnh vẽ mỗi khung

Cảnh trống: 0.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 5 | 1 (−80%) | 1 (−80%) | 1 (−80%) | không đo | không đo | không đo |
| FreeNormalStand · 10 | 44 | 10 (−77%) | 10 (−77%) | 10 (−77%) | không đo | không đo | không đo |
| FreeNormalStand · 50 | 224 | 45 (−80%) | 45 (−80%) | 50 (−78%) | không đo | không đo | không đo |
| FreeNormalStand · 100 | 452 | 90 (−80%) | 90 (−80%) | 100 (−78%) | không đo | không đo | không đo |
| FreeNormalStand · 200 | 916 | 172 (−81%) | 172 (−81%) | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 4 | 1 (−75%) | 1 (−75%) | 1 (−75%) | không đo | không đo | không đo |
| DartThrow · 10 | 47 | 10 (−79%) | 10 (−79%) | 10 (−79%) | không đo | không đo | không đo |
| DartThrow · 50 | 236 | 45 (−81%) | 45 (−81%) | 50 (−79%) | không đo | không đo | không đo |
| DartThrow · 100 | 472 ±0 | 90 (−81%) | 90 (−81%) | 100 (−79%) | không đo | không đo | không đo |
| DartThrow · 200 | 948 ±2 | 172 (−82%) | 172 (−82%) | 200 (−79%) | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 4 | 1 (−75%) | 1 (−75%) | 1 (−75%) | không đo | không đo | 1 (−75%) |
| Trộn clip và hướng · 10 | 44 | 9 (−80%) | 9 (−80%) | 10 (−77%) | không đo | không đo | 10 (−77%) |
| Trộn clip và hướng · 50 | 229 ±0 | 48 (−79%) | 48 (−79%) | 50 (−78%) | không đo | không đo | 50 (−78%) |
| Trộn clip và hướng · 100 | không đo | 91 | 91 | 100 | 100 | 100 | 100 |
| Trộn clip và hướng · 200 | không đo | 171 | 171 | 200 | 200 | 200 | 200 |
| Trộn clip và hướng · 500 | 2 327 ±0 | 431 (−81%) | 431 (−81%) | 500 (−79%) | không đo | không đo | 500 (−79%) |

## PSS lúc làm nóng, MiB (mẫu cuối, còn tụt)

Cảnh trống: 199,8.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 213,6 | 211,4 | 206,3 | 214,5 | không đo | không đo | không đo |
| FreeNormalStand · 10 | 218,4 | 214,5 | 207,9 | 213,8 | không đo | không đo | không đo |
| FreeNormalStand · 50 | 215,6 | 210,0 | 211,1 | 204,8 | không đo | không đo | không đo |
| FreeNormalStand · 100 | 218,2 | 210,9 | 210,2 | 208,5 | không đo | không đo | không đo |
| FreeNormalStand · 200 | 219,4 | 210,4 | 207,1 | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 214,7 | 211,1 | 203,4 | 212,5 | không đo | không đo | không đo |
| DartThrow · 10 | 218,5 | 210,9 | 207,2 | 214,0 | không đo | không đo | không đo |
| DartThrow · 50 | 213,8 | 208,6 | 209,4 | 204,7 | không đo | không đo | không đo |
| DartThrow · 100 | 217,7 | 210,5 | 206,2 | 207,3 | không đo | không đo | không đo |
| DartThrow · 200 | 219,8 | 209,6 | 208,2 | 208,3 | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 214,1 | 214,8 | 207,0 | 203,8 | không đo | không đo | 213,9 |
| Trộn clip và hướng · 10 | 215,7 | 210,4 | 207,3 | 215,3 | không đo | không đo | 208,4 |
| Trộn clip và hướng · 50 | 213,9 | 209,4 | 207,3 | 213,1 | không đo | không đo | 205,6 |
| Trộn clip và hướng · 100 | không đo | 209,9 | 211,7 | 208,7 | 207,8 | 209,7 | 210,0 |
| Trộn clip và hướng · 200 | không đo | 212,1 | 213,2 | 207,9 | 209,0 | 210,2 | 212,0 |
| Trộn clip và hướng · 500 | 228,8 | 219,4 | 218,2 | 214,4 | không đo | không đo | 220,7 |

## PSS cao nhất trong ba mẫu, MiB

Cảnh trống: 216,2.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 233,7 | 229,5 | 223,0 | 231,7 | không đo | không đo | không đo |
| FreeNormalStand · 10 | 247,9 | 233,2 | 224,3 | 230,6 | không đo | không đo | không đo |
| FreeNormalStand · 50 | 235,3 | 237,9 | 227,3 | 221,7 | không đo | không đo | không đo |
| FreeNormalStand · 100 | 237,4 | 230,0 | 226,7 | 224,4 | không đo | không đo | không đo |
| FreeNormalStand · 200 | 239,9 | 228,9 | 223,6 | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 233,8 | 229,3 | 219,4 | 237,8 | không đo | không đo | không đo |
| DartThrow · 10 | 248,1 | 229,2 | 223,5 | 230,8 | không đo | không đo | không đo |
| DartThrow · 50 | 235,0 | 225,9 | 226,0 | 221,3 | không đo | không đo | không đo |
| DartThrow · 100 | 247,6 | 223,2 | 217,5 | 224,4 | không đo | không đo | không đo |
| DartThrow · 200 | 240,0 | 232,3 | 225,0 | 224,6 | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 238,6 | 242,8 | 223,6 | 215,4 | không đo | không đo | 233,0 |
| Trộn clip và hướng · 10 | 234,8 | 233,1 | 223,5 | 240,9 | không đo | không đo | 220,5 |
| Trộn clip và hướng · 50 | 234,6 | 231,9 | 217,6 | 229,8 | không đo | không đo | 224,6 |
| Trộn clip và hướng · 100 | không đo | 229,1 | 228,2 | 225,5 | 228,9 | 229,6 | 238,3 |
| Trộn clip và hướng · 200 | không đo | 230,6 | 229,9 | 219,5 | 220,9 | 230,1 | 231,0 |
| Trộn clip và hướng · 500 | 249,2 | 246,8 | 234,6 | 229,1 | không đo | không đo | 243,6 |

## GL mtrack, MiB

Cảnh trống: 40,7.

| Clip · số nhân vật | Baseline | Xếp chặt | Xếp chặt + ASTC | Xếp chặt + ASTC, vẽ lưới | A · rigid | B · mesh | C · lai + ASTC |
|---|---:|---:|---:|---:|---:|---:|---:|
| FreeNormalStand · 1 | 47,5 | 44,6 | 41,1 | 41,1 | không đo | không đo | không đo |
| FreeNormalStand · 10 | 47,5 | 44,4 | 41,1 | 41,1 | không đo | không đo | không đo |
| FreeNormalStand · 50 | 47,9 | 44,6 | 41,1 | 41,1 | không đo | không đo | không đo |
| FreeNormalStand · 100 | 50,4 | 44,4 | 41,1 | 41,4 | không đo | không đo | không đo |
| FreeNormalStand · 200 | 53,1 | 44,6 | 41,2 | không đo | không đo | không đo | không đo |
| DartThrow · 1 | 47,5 | 44,8 | 41,3 | 41,3 | không đo | không đo | không đo |
| DartThrow · 10 | 47,5 | 44,8 | 41,1 | 41,2 | không đo | không đo | không đo |
| DartThrow · 50 | 47,8 | 44,3 | 41,0 | 41,2 | không đo | không đo | không đo |
| DartThrow · 100 | 50,4 | 44,9 | 41,1 | 41,2 | không đo | không đo | không đo |
| DartThrow · 200 | 53,1 | 44,6 | 41,4 | 41,4 | không đo | không đo | không đo |
| Trộn clip và hướng · 1 | 47,5 | 44,7 | 41,1 | 41,3 | không đo | không đo | 41,4 |
| Trộn clip và hướng · 10 | 47,5 | 44,7 | 41,3 | 41,2 | không đo | không đo | 41,4 |
| Trộn clip và hướng · 50 | 47,8 | 44,5 | 41,3 | 41,3 | không đo | không đo | 41,4 |
| Trộn clip và hướng · 100 | không đo | 44,4 | 41,1 | 41,2 | 41,2 | 41,4 | 41,4 |
| Trộn clip và hướng · 200 | không đo | 44,6 | 41,4 | 41,4 | 41,2 | 45,7 | 43,7 |
| Trộn clip và hướng · 500 | 60,7 | 46,8 | 43,5 | 46,3 | không đo | không đo | 52,3 |

## PSS khi máy đã ổn định, 100 nhân vật trộn clip

| Bản | Lần mở app | PSS MiB | Tăng so với cảnh trống | Phần tăng so với baseline | Mẫu cao nhất | GL mtrack |
|---|---:|---:|---:|---:|---:|---:|
| Cảnh trống | 3 | 197,4 ±0,2 | 0,0 | – | 200,4 | 40,6 |
| Baseline | 3 | 214,1 ±0,2 | 16,7 | – | 219,5 | 50,4 |
| Xếp chặt | 3 | 207,4 ±0,1 | 9,9 | −40% | 211,8 | 44,5 |
| Xếp chặt + ASTC | 3 | 203,9 ±0,2 | 6,5 | −61% | 207,2 | 41,1 |
| Xếp chặt + ASTC, vẽ lưới | 3 | 205,7 ±0,1 | 8,2 | −51% | 209,0 | 41,2 |
| A · rigid | 3 | 205,6 ±0,1 | 8,2 | −51% | 209,0 | 40,9 |
| B · mesh | 3 | 207,0 ±0,8 | 9,6 | −43% | 212,2 | 41,4 |
| C · lai + ASTC | 3 | 206,4 ±0,6 | 8,9 | −46% | 211,5 | 41,4 |

## Số bộ hình khác nhau được nạp, đủ 8 hướng

PSS khi chưa nạp: 196,9 MiB.

| Bản · số action | Lần mở app | Texture thật MiB | PSS tăng MiB | GL mtrack tăng MiB | PSS tăng so với baseline | Nạp ms |
|---|---:|---:|---:|---:|---:|---:|
| Baseline · 2 | 3 | 13,0 | 27,7 ±0,3 | 20,9 | – | 71 ±2 |
| Xếp chặt · 2 | 3 | 2,9 | 19,9 ±5,2 | 14,3 | −28% | 31 ±2 |
| Xếp chặt + ASTC · 2 | 3 | 0,7 | 6,2 ±0,1 | 0,7 | −78% | 28 ±4 |
| Baseline · 10 | 3 | 53,5 | 84,4 ±0,5 | 74,3 | – | 311 ±19 |
| Xếp chặt · 10 | 3 | 17,5 | 48,8 ±5,0 | 40,6 | −42% | 157 ±4 |
| Xếp chặt + ASTC · 10 | 3 | 4,4 | 13,5 ±0,3 | 5,2 | −84% | 117 ±2 |
| Baseline · 20 | 3 | 120,8 | 184,8 ±3,7 | 170,8 | – | 685 ±4 |
| Xếp chặt · 20 | 3 | 36,3 | 75,9 ±0,2 | 64,6 | −59% | 317 ±2 |
| Xếp chặt + ASTC · 20 | 3 | 9,1 | 31,6 ±4,3 | 20,9 | −83% | 227 ±1 |
| Baseline · 46 | 3 | 276,8 | 415,5 ±1,0 | 390,1 | – | 1 660 ±76 |
| Xếp chặt · 46 | 3 | 84,5 | 169,6 ±0,7 | 149,8 | −59% | 746 ±103 |
| Xếp chặt + ASTC · 46 | 3 | 21,1 | 47,1 ±0,0 | 28,7 | −89% | 514 ±2 |

## Nạp và bỏ gói, đủ 8 hướng, hai clip

| Bản | Lần đầu ms | Nạp lại ms | Texture còn sau khi bỏ | Buffer còn sau khi bỏ |
|---|---:|---:|---:|---:|
| Baseline | 40,1 ±10,8 | 35,9 ±2,3 | 0 byte | 0 byte |
| Xếp chặt | 22,2 ±4,1 | 19,5 ±1,9 | 0 byte | 0 byte |
| Xếp chặt + ASTC | 8,0 ±0,1 | 7,6 ±3,7 | 0 byte | 0 byte |
| Xếp chặt + ASTC, vẽ lưới | 14,7 ±0,2 | 11,3 ±3,3 | 0 byte | 0 byte |
| A · rigid | 13,4 ±2,2 | 10,5 ±0,4 | 0 byte | 0 byte |
| B · mesh | 34,4 ±1,1 | 28,6 ±0,3 | 0 byte | 0 byte |
| C · lai + ASTC | 31,8 ±4,1 | 26,4 ±0,5 | 0 byte | 0 byte |

## Nhiệt độ và nguồn

| Mục | Giá trị |
|---|---:|
| Từ – đến | 2026-12-28 13:26:36 – 2026-12-29 01:45:11 |
| Pin °C | 19,4–23,0 |
| Mức pin % | 96,0–98,0 |
| Cắm USB | true |
| Cảm biến AP °C, sau case | 24,1–37,1 |
| Cảm biến SKIN °C, sau case | 25,5–34,0 |
| Trạng thái thermal cao nhất | 0 |

## Không đo được

| Mục | Lý do |
|---|---|
| Thời gian GPU | Mali-G615 trả 0 cho bộ đếm của Godot |
| FPS khi bỏ chặn 90 Hz | `build.sh` đặt `vsync_mode=0` nhưng máy vẫn báo `vsync: 1` |
| Đỉnh RAM thật | Chỉ có ba mẫu PSS mỗi lần mở app |
| CPU cả khung | Chỉ đo phần script và phần gọi vẽ của viewport |
| PSS sau khi bỏ gói | Case nạp/bỏ chỉ đọc bộ đếm của Godot |
| Nạp lạnh từ bộ nhớ máy | Tiến trình mới nhưng Android có thể còn giữ file trong cache |
