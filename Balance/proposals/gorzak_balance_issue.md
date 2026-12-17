# \[BALANCE\] Reduce Gorzak's attack telegraph duration to increase boss difficulty

-   **Mức độ nghiêm trọng:** `High`

------------------------------------------------------------------------

## 1. Vấn đề

Gorzak hiện có thời gian cảnh báo trước đòn đánh (Attack Telegraph
Duration) tương đối dài, khiến người chơi có quá nhiều thời gian để nhận
biết và né tránh các kỹ năng của boss.

Mặc dù các đòn đánh có phạm vi nguy hiểm và khả năng gây sát thương đáng
kể, thời gian cảnh báo hiện tại khiến chúng trở nên dễ đoán, làm giảm áp
lực trong quá trình giao tranh.

Các vấn đề chính:

1.  **Ground Slam:** Thời gian cảnh báo 1.2 giây quá dài, cho phép người
    chơi dễ dàng di chuyển khỏi vùng nguy hiểm.
2.  **Spin:** Telegraph 0.5 giây khiến người chơi có nhiều thời gian để
    nhận biết hướng tấn công và né tránh.
3.  **Thrust:** Telegraph 0.375 giây khiến đòn đánh thiếu tính bất ngờ.
4.  **Drop Attack:** Thời gian cảnh báo 0.9 giây khiến người chơi dễ
    dàng rời khỏi khu vực Gorzak chuẩn bị đáp xuống.

Vấn đề lớn nhất là Gorzak chưa tạo đủ áp lực trong giao tranh vì người
chơi có thể né tránh phần lớn các đòn đánh mà không cần phản ứng nhanh
hoặc quan sát kỹ hành vi của boss.

------------------------------------------------------------------------

## 2. Giải pháp cân bằng đề xuất

### 2.1 Ground Slam (Đập Đất)

  Thuộc tính             Hiện tại     Đề xuất
  -------------------- ---------- -----------
  Telegraph Duration        1.20s   **0.80s**

**Mục tiêu:** - Giảm thời gian phản ứng của người chơi trước đòn đánh
diện rộng. - Tăng áp lực khi Gorzak sử dụng Ground Slam. - Buộc người
chơi phải chủ động quan sát và di chuyển sớm hơn.

### 2.2 Spin (Chém Xoáy)

  Thuộc tính             Hiện tại     Đề xuất
  -------------------- ---------- -----------
  Telegraph Duration        0.50s   **0.35s**

**Mục tiêu:** - Khiến đòn Chém Xoáy khó né tránh hơn. - Giảm thời gian
người chơi có thể phản ứng sau khi boss chuẩn bị tấn công. - Tăng tính
nguy hiểm của các đòn đánh ở cự ly gần.

### 2.3 Thrust (Đâm Rìu)

  Thuộc tính             Hiện tại     Đề xuất
  -------------------- ---------- -----------
  Telegraph Duration       0.375s   **0.25s**

**Mục tiêu:** - Tăng tốc độ triển khai đòn đâm. - Giảm thời gian người
chơi có thể phản ứng khi Gorzak nhắm mục tiêu. - Khiến người chơi phải
chú ý hơn đến hướng và hoạt ảnh chuẩn bị của boss.

### 2.4 Rising / Wave (Chém Hất / Sóng Gió)

  Thuộc tính             Hiện tại          Đề xuất
  -------------------- ---------- ----------------
  Telegraph Duration       0.182s   **Giữ nguyên**

**Mục tiêu:** - Không tiếp tục giảm thời gian cảnh báo vì đòn đánh vốn
đã có Telegraph rất ngắn. - Tránh khiến kỹ năng trở nên quá khó né. -
Giữ nguyên cơ chế và độ khó hiện tại của Wave.

### 2.5 Drop Attack (Đòn Đáp Xuống)

  Thuộc tính             Hiện tại     Đề xuất
  -------------------- ---------- -----------
  Telegraph Duration        0.90s   **0.60s**

**Mục tiêu:** - Giảm thời gian cảnh báo trước khi Gorzak đáp xuống. -
Tăng áp lực khi boss xuất hiện và triển khai đòn tấn công. - Vẫn duy trì
cơ hội để người chơi nhận biết và tránh vùng nguy hiểm.

------------------------------------------------------------------------

## 3. Các yêu cầu kỹ thuật

-   **Giữ nguyên Telegraph:** Không loại bỏ vùng cảnh báo của bất kỳ kỹ
    năng nào.
-   **Đồng bộ thời điểm:** Điều chỉnh Telegraph Duration cùng thời điểm
    kích hoạt sát thương để vùng cảnh báo và đòn đánh luôn khớp nhau.
-   **Giữ nguyên Damage:** Không thay đổi sát thương của các kỹ năng.
-   **Giữ nguyên Attack Range:** Không thay đổi phạm vi tấn công.
-   **Giữ nguyên Cooldown:** Không thay đổi thời gian hồi chiêu hoặc tần
    suất sử dụng kỹ năng.
-   **Giữ nguyên Wave:** Không điều chỉnh thời gian Telegraph của Rising
    / Wave.

------------------------------------------------------------------------

## 4. Kết quả mong muốn

Sau khi cân bằng:

-   Gorzak trở nên nguy hiểm và khó né tránh hơn.
-   Người chơi cần phản ứng nhanh hơn trước các đòn đánh của boss.
-   Các kỹ năng tạo được áp lực lớn hơn mà không cần tăng sát thương.
-   Telegraph vẫn được duy trì để đảm bảo tính công bằng và khả năng đọc
    tình huống.
-   Không xuất hiện tình trạng Telegraph biến mất trước khi sát thương
    được kích hoạt.
-   Không biến Gorzak thành boss có những đòn đánh không thể né tránh.

**Nguyên tắc cân bằng:** Tăng độ khó bằng cách rút ngắn thời gian cảnh
báo, không loại bỏ khả năng nhận biết và phản ứng của người chơi.

------------------------------------------------------------------------

## 5. Nguồn đối chiếu

**File liên quan:** - `Scene/Enemies/Boss/OrcWarlord/orc_warlord.gd` -
`Scene/Enemies/Boss/OrcWarlord/orc_warlord_hazard.gd` -
`Scene/Balance/Bosses/orc_warlord.tres`

**Các thông số cần điều chỉnh:**

  Kỹ năng           Giá trị hiện tại   Giá trị đề xuất
  --------------- ------------------ -----------------
  Ground Slam                  1.20s             0.80s
  Spin                         0.50s             0.35s
  Thrust                      0.375s             0.25s
  Rising / Wave               0.182s            0.182s
  Drop Attack                  0.90s             0.60s

**Status:** `Proposed`
