# Gameplay integration verification

## Phạm vi và baseline

Nhánh `qa/gameplay-integration` bổ sung ba bài kiểm thử production scene và gate
30/144 FPS vào workflow `.github/workflows/ci.yml` hiện có. Mục tiêu là phát hiện
lỗi kết nối khởi tạo, chuyển scene, combat, phần thưởng và Retry giữa hai lượt chơi.
Diff so với development chỉ gồm test, runner, CI và tài liệu; không đổi gameplay,
balance, UI, AI hoặc asset. Mỗi suite có đủ `.gd`, `.gd.uid` và `.tscn`.

- Ngày quan sát: **18/12/2026**, múi giờ Asia/Saigon; môi trường local Windows, headless.
- Godot local: **4.7.2.stable.official.ed1daf0bf**; CI cấu hình Godot **4.7.2**.
- Development: `a80b5093250e99cb4d50c8d14063aa07654002c6` (PR #125, Skeleton King).
- Merge đồng bộ: `00fd9a59a13e7897c52de6b989e457d19a0cf197`; giữ lịch sử các commit QA.
- Source được kiểm chứng cuối: `593e35e5bb16df8d35765d4a08d8c716764f65a5`.
  Commit tài liệu này không đổi source thực thi.

## Matrix và scenario được bao phủ

| Suite | Seed | Hero | 30 FPS | 144 FPS |
|---|---|---|---|---|
| `test_gameplay_integration_smoke` | `GAMEPLAY-SMOKE-1` | Pyrois (index 2) | PASS 18/18 | PASS 18/18 |
| `test_gameplay_entry_flow` | `GAMEPLAY-ENTRY-2` | Miyabi (index 6) | PASS 22/22 | PASS 22/22 |
| `test_gameplay_run_lifecycle` | `GAMEPLAY-ENTRY-2` | Pyrois → Miyabi | PASS 62/62 | PASS 62/62 |

- **Smoke:** khởi tạo Dungeon production, entities-ready đúng một lần, hero/inventory,
  tileset/phòng/boss/enemy hợp lệ; đưa hero vào phòng bằng vị trí, rồi xác minh physics
  production kích hoạt enemy và bịt cửa, không gọi `lock_room()` trực tiếp.
- **Entry Flow:** bấm START ở Main Menu → click chọn hero → START bằng keyboard →
  Not Now → tương tác Rune Portal và xác nhận → cùng hero được chuyển vào Dungeon.
  Kiểm tra seed/run/floor, HP/armor/inventory/equipment/wallet giữ nguyên; đi bằng
  input thật từ phòng đầu vào combat và xác minh enemy/cửa phòng hoạt động.
- **Lifecycle:** hai lượt trong cùng process. Khởi tạo Dungeon → đi vào combat →
  damage API production giết enemy → coin spawn và tự bay về hero → damage API
  giết hero → Game Over thật → click Retry → chọn hero khác → portal → combat lần hai.
  Quan sát nhặt **3 coin** ở cả hai FPS: wallet/run coins tăng đúng 3, history ghi
  đúng thưởng, Game Over không cộng lại; Retry giữ wallet trong RAM/đĩa, reset run coins.
  Run ID tăng đúng; weak reference xác nhận các node lượt cũ đã được giải phóng;
  hero mới nhận input, không kẹt pause/Game Over/tutorial/combat.

Sáu precondition reset được đặt có kiểm soát sau Game Over, khi tree đang pause:
`floor_vitality_gained=2`, `potion_max_hp_gained=4`, potion/thorns/armor-break/lightning
cooldown lần lượt `15/12/9/6`. Test xác nhận từng giá trị khác 0 ngay trước Retry,
về 0 sau Retry và hero mới không kế thừa bonus/cooldown cũ. Kill, coin và recording
khác 0 được tạo bởi luồng gameplay thật.

## Chạy local và CI

Từ root repo, dùng Python 3 và executable Godot 4.7.2. Trên Windows có thể thay
`python3` bằng `py -3`; thay `godot` bằng đường dẫn executable local nếu cần.

```sh
python3 tests/run_tutorial_verification.py --godot godot --timeout 90 --cross-fps --suites test_gameplay_integration_smoke test_gameplay_entry_flow test_gameplay_run_lifecycle
python3 -m unittest discover -s tests -p test_tutorial_runner.py -v
git diff --check origin/development...HEAD
```

Workflow hiện có chạy đúng lệnh gameplay trên trong bước
**Gate Gameplay Smoke, Entry Flow and Run Lifecycle at 30 and 144 FPS**, sau Python
runner regression và trước Elite/Tutorial regression, unit/property test và benchmark
trong job chính. Không có `continue-on-error` ở gate; runner trả lỗi nếu bất kỳ lượt
nào fail. Job Tutorial Final Safety riêng vẫn chạy song song theo workflow hiện có.

## Cô lập và tiêu chí chấp nhận evidence

- Mỗi invocation có project copy mới, tên project riêng và source manifest; dùng lại
  import cache của resource còn tồn tại, import một lần cho toàn bộ các lượt.
  Mỗi suite/FPS có `APPDATA`, `LOCALAPPDATA`, `XDG_DATA_HOME` riêng. Hai lượt trong
  Lifecycle dùng cùng process/profile để phát hiện state tồn dư giữa các run.
- SaveGuard khôi phục run save bytes và dữ liệu seed/history đã chụp. Wallet phát sinh
  nằm trong profile dùng một lần. Cleanup giải phóng scene, thả input và gỡ pause;
  Lifecycle kiểm tra group hero/enemy rỗng và weak reference lượt cũ không còn sống.
- Runtime logger bao phủ khởi tạo đến teardown, xuất lỗi thành `[RUNTIME]`.
  Smoke có watchdog 20 giây; Entry/Lifecycle 60 giây; runner timeout 90 giây/process
  trong lệnh kiểm chứng và CI; gate có giới hạn 15 phút.
- Mỗi lượt phải có đúng một marker tương ứng:
  `[GAMEPLAY_INTEGRATION_SMOKE_COMPLETE]`, `[GAMEPLAY_ENTRY_FLOW_COMPLETE]`,
  `[GAMEPLAY_RUN_LIFECYCLE_COMPLETE]`; đúng một summary `TEST RESULTS` với số PASS
  dương, 0 FAILED; exit code 0 và không có runtime/error/fail output.
  Marker vẫn có thể xuất hiện khi assertion fail, nên không được dùng marker riêng
  lẻ để kết luận PASS. Timeout (124), lỗi exit, summary thiếu/trùng hoặc marker
  thiếu/trùng đều bị từ chối.
- `GAMEPLAY_SUITES` thuộc nhóm chạy đa FPS riêng với trace suite. Runner kiểm tra
  mỗi cặp suite/FPS có đúng một kết quả, đủ 30 và 144; gameplay không yêu cầu trace.
  Python regression kiểm tra lịch sáu lượt, một import, profile riêng và các output lỗi.
- Local evidence nằm tại `.godot/tutorial_verification/run-*/`: `results.json`,
  `source_manifest.json`, `profile.json` và log từng lượt; kết quả được lưu sau mỗi
  process. Artifact CI `tutorial-existing-evidence` dùng `if: always()` thu results,
  manifest và log kể cả khi gate fail. Khi job bị hủy sớm, upload không được bảo đảm.
  Không commit log, cache hoặc save vào repo.

## Kết quả và trạng thái CI

Final local evidence: `.godot/tutorial_verification/run-1vex3sj5/`, đủ sáu lượt,
`fps_complete=true`, exit code đều 0 và không có lỗi runtime. Python runner **19/19
PASS**; `git diff --check origin/development...HEAD` **PASS**.

Source manifest SHA-256:
`64078696094eea9c8bdab51d22f10548f956d895e469176439c44bc01b75101f`.
Manifest trùng evidence Commit 5 tại `run-f48vxq_6`, tái sử dụng kết quả coin
**38/38 PASS** và wallet **47/47 PASS**, đều 144 FPS. Skeleton King sau merge tại
`run-6jb08nb5`: **65/65 PASS**, 144 FPS; source production/test Skeleton King không
đổi kể từ lần đó. Không chạy lại regression dài hoặc benchmark local.

Snapshot CI trên source `593e35e`:
[GitHub Actions run #248](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions/runs/50239759296).
Tại thời điểm kiểm tra, workflow **in_progress**, chưa có kết luận toàn workflow:

| Thành phần CI | Quan sát |
|---|---|
| Python runner regression và Gameplay Gate sáu lượt | success |
| Elite suites, Ada compatibility và regressions | success |
| Job Tutorial Final Safety and Cold Relaunch | success |
| Tutorial Movement/Combat | in_progress |
| Dungeon benchmark và các regression phía sau trong job chính | pending |

Phải xem lại run/commit thực tế trước merge. Commit tài liệu chưa được push, nên
chưa có workflow riêng cho commit này; không coi trạng thái pending là PASS.

## Giới hạn và residual risks

Coverage dùng hai seed, Pyrois/Miyabi và Floor 1; không suy rộng sang mọi hero,
seed/floor, Elite/reward balance hoặc VT074/BT3. `--max-fps` là render cap 30/144,
không đo sustained FPS hoặc đổi physics tick. Headless không xác nhận hình ảnh,
audio, DPI/focus thật, controller hoặc performance trên máy người chơi.
Portal có setup vị trí để vào talk range; enemy/hero nhận damage API trực tiếp.
Bonus/cooldown dùng fixture reset, không chứng minh chuỗi kiếm bonus qua boss/potion.
Hai run trong một process không thay thế cold relaunch, stress dài hay kiểm tra rò rỉ
bộ nhớ toàn ứng dụng. Kết quả regression/benchmark đầy đủ còn chờ CI.

## Kiểm chứng thủ công trước phát hành

- [ ] Trên bản build có cửa sổ và profile test riêng: START, chọn hero, Not Now,
  portal, movement/combat; thử seed custom và random, hero ngoài Pyrois/Miyabi.
- [ ] Quan sát coin rơi/nhặt, HUD wallet, chết trong combat, Game Over và Retry;
  chọn hero khác, vào combat lần hai, không kẹt pause/input và không cộng thưởng lại.
- [ ] Kiểm tra resize/DPI, focus loss/return, keyboard/mouse và audio trong các UI này.
- [ ] Đóng/mở lại build, đối chiếu wallet/history/seed đã lưu; kiểm tra log không có
  lỗi runtime và tài khoản test không ảnh hưởng save cá nhân.

## Checklist chuẩn bị Pull Request vào development

- [x] Rà soát toàn bộ diff với `origin/development`: test/CI/docs, không có production
  ngoài phạm vi, debug code, asset thừa, log/cache/save cá nhân; đủ scene và UID.
- [x] Giữ nguyên lịch sử QA; development `a80b509` đã được merge local riêng.
- [x] Sáu lượt gameplay, Python regression và diff check cuối PASS; evidence có nguồn.
- [x] CI hiện có chứa đủ ba suite × hai FPS và artifact khi fail.
- [ ] Chờ người dùng cho phép push/tạo PR; base `development`, head `qa/gameplay-integration`.
- [ ] Xác nhận CI đầy đủ trên revision cần review, benchmark artifact và các regression
  còn pending; cập nhật evidence nếu source thay đổi, không tự merge/rebase.
- [ ] Hoàn tất manual checklist trước phát hành; PR mô tả coverage, kết quả và giới hạn.

Sẵn sàng chuẩn bị PR để review. CI toàn bộ và manual release checks vẫn là các bước
cần hoàn tất trước quyết định merge/phát hành.
