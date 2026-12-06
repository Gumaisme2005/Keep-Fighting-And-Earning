# [BALANCE] Rebalance Ada Wong basic attack spam, Fan Kick control, and Takedown burst

- **Labels gợi ý:** `balance`, `combat`, `hero`
- **Mức độ nghiêm trọng:** `High`

---

## 1. Vấn đề

Ada Wong hiện có bộ kỹ năng khá mạnh và an toàn cùng lúc:

- **Đánh thường** bắn nhanh, dễ spam.
- **Fan Kick (RMB)** vừa gây sát thương diện rộng, vừa đẩy lùi, vừa làm choáng, lại có trạng thái tránh sát thương trong lúc thi triển.
- **Takedown (Q)** kết liễu quái thường ngay lập tức và gây **50% HP tối đa lên Boss**.

Khi kết hợp lại, Ada Wong có thể vừa gây sát thương ổn định từ xa, vừa kiểm soát giao tranh tốt, vừa sở hữu kỹ năng burst rất mạnh lên mục tiêu quan trọng.

Vấn đề lớn nhất hiện tại là:
1. **Đánh thường quá dễ spam**, tạo cảm giác an toàn quá mức.
2. **Fan Kick quá đa dụng** so với cooldown 3 giây.
3. **Takedown gây sát thương lên Boss quá cao**, dễ vượt quá mức sức mạnh hợp lý của một kỹ năng Q.

---

## 2. Giải pháp cân bằng đề xuất

### 2.1 Basic Attack
| Thuộc tính | Hiện tại | Đề xuất |
|---|---:|---:|
| Attack Cooldown | 0.28s | **0.40s** |

**Mục tiêu:**  
Giảm khả năng spam đạn liên tục, buộc người chơi canh nhịp bắn tốt hơn, đồng thời giữ Ada Wong là một ranged assassin chứ không biến thành “machine gun” quá an toàn.

---

### 2.2 Fan Kick (RMB)
| Thuộc tính | Hiện tại | Đề xuất |
|---|---:|---:|
| Cooldown | 3.0s | **5.0s** |
| Daze Duration | 0.9s | **0.5s** |
| Knockback | 36.0 | **24.0** |
| Damage Multiplier | 2x | Giữ nguyên |

**Mục tiêu:**  
Giữ Fan Kick là công cụ tự vệ và khống chế gần, nhưng không cho phép spam liên tục để vừa gây damage, vừa đẩy lùi, vừa làm choáng quá thường xuyên.

---

### 2.3 Takedown (Q)
| Tình huống | Hiện tại | Đề xuất |
|---|---|---|
| Quái thường | Kết liễu ngay lập tức | **Chỉ kết liễu nếu mục tiêu còn ≤35% HP** |
| Boss | Gây 50% max HP | **Gây 20% max HP, tối đa 30 damage** |
| Cooldown | 22s | Giữ nguyên |
| CDR riêng | Tối đa 30% | Giữ nguyên |

**Nếu quái thường >35% HP:**  
Takedown không kết liễu ngay mà thay vào đó gây **3x damage của đòn đánh thường**.

**Mục tiêu:**  
- Giữ Q là kỹ năng “finisher”.
- Không biến Q thành nút xóa quái thường vô điều kiện.
- Không để Q phá vỡ các trận boss chỉ bằng 1–2 lần dùng.

---

## 3. Kết quả mong muốn

Sau khi cân bằng:

- Ada Wong vẫn là một nhân vật cơ động, chính xác, thiên về ám sát.
- Đánh thường không còn quá dễ spam.
- Fan Kick vẫn hữu ích nhưng không áp đảo nhịp giao tranh.
- Takedown trở thành kỹ năng kết liễu đúng nghĩa, không phải công cụ burst boss quá mức.
- Ada Wong vẫn giữ được bản sắc, nhưng không vượt trội quá xa so với các nhân vật khác.

---

## 4. Nguồn đối chiếu

**File liên quan:**
- `Scene/Balance/Heroes/ada_wong.tres`
- `Scene/Character/AdaWong/ada_wong.gd`
- `Scene/Character/AdaWong/ada_util.gd`

**Các thông số hiện tại cần điều chỉnh:**
- `attack_cooldown = 0.28`
- `fan_kick_cooldown = 3.0`
- `fan_kick_daze = 0.9`
- `fan_kick_knockback = 36.0`
- `takedown_boss_hp_ratio = 0.5`

**Status:** Proposed
