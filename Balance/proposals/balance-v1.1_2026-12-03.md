## 1. Lương Thơ — White Moon gần như bất tử khi kết hợp Enchant

### Vấn đề

White Moon hiện cung cấp **12 giây miễn nhiễm toàn bộ sát thương**, đồng thời tăng sát thương, tốc độ đánh, tốc độ chạy và khả năng xuyên mục tiêu.

Hồi chiêu 20 giây bắt đầu ngay khi kích hoạt Q, dẫn đến tương tác mất cân bằng với các Enchant/Perk giảm hồi chiêu:

| CDR | Hồi chiêu White Moon | Thời gian biến hình |
|---|---:|---:|
| 0% | 20s | 12s |
| 25% — Đồng Hồ Cát Cổ | 15s | 12s |
| 50% | 10s | 12s |
| 60% — CDR tối đa | 8s | 12s |

Khi CDR đạt 50–60%, kỹ năng hồi xong trước khi trạng thái biến hình kết thúc. Nhân vật có thể kích hoạt lại Q ngay sau khi trở về dạng thường, tạo vòng lặp gần như bất tử.

### Giải pháp đề xuất

- **White Moon:** Giữ thời gian biến hình 12 giây nhưng chỉ miễn sát thương hoàn toàn trong **2.5 giây đầu**.
- **9.5 giây còn lại:** Giảm **30% sát thương nhận vào**, thay vì miễn nhiễm tuyệt đối.
- **Hồi chiêu Q:** Tăng từ **20s lên 24s**.
- **Giới hạn CDR riêng cho White Moon:** **30%**, tương đương hồi chiêu tối thiểu **16.8s**.
- Giữ nguyên các buff tấn công để bảo toàn bản sắc nhân vật.
- Đảm bảo giảm sát thương không làm đòn đánh hợp lệ bị làm tròn về 0.
- Chỉ giới hạn CDR đối với White Moon, **không giảm sức mạnh chung của Đồng Hồ Cát Cổ hay các Perk khác**.

https://github.com/user-attachments/assets/ea861303-1c31-4e19-83c2-34f0c6dfa9d7

---

## 2. Doraemon — Hồi phục và tích Super không giới hạn

### Vấn đề

Dorayaki (F) hiện cho phép:

- Hồi 1 HP.
- Nhận 40 Power.
- Hồi chiêu 12 giây.
- Không tiêu hao vật phẩm.

Người chơi có thể đứng tại khu vực an toàn và liên tục sử dụng F để hồi HP, tích Power. Sau ba lần sử dụng, Doraemon nhận 120 Power, đủ kích hoạt nhiều loại Super.

Kết hợp với 20 Gadget, nhiều kỹ năng phòng thủ và khả năng miễn nhiễm sát thương, Doraemon có lợi thế quá lớn trong việc quản lý tài nguyên.

### Giải pháp đề xuất

| Cơ chế | Hiện tại | Đề xuất |
|---|---|---|
| Dorayaki cooldown | 12s | **20s** |
| Hồi HP | +1 | Giữ +1 |
| Power nhận được | +40 | **0** |
| Số lần sử dụng | Không giới hạn | **2 lần/tầng** |
| Sử dụng khi đầy HP | Vẫn kích hoạt | Không kích hoạt, không trừ lượt |

- Power cần được tích lũy chủ yếu thông qua chiến đấu.
- Giới hạn Dorayaki chỉ reset khi chuyển sang tầng mới.
- Giữ nguyên 20 Gadget và 10 Super ở lần cân bằng đầu tiên.
- Chưa giảm sát thương của Doraemon nếu chưa có số liệu playtest.

Mục tiêu là giữ sự đa dụng của Doraemon nhưng không cho phép hồi phục và tích Super miễn phí vô hạn.

---

## 3. Shop — Không nhất quán ngôn ngữ

### Vấn đề

Các giao diện Shop đang sử dụng tiếng Anh và tiếng Việt xen kẽ.

Ví dụ trong Mage Shop:

- Nút chức năng: `BUY`, `OWNED`, `SOLD` — tiếng Anh.
- Tên Perk: `Đồng Hồ Cát Cổ`, `Chiến Hài Phong Linh` — tiếng Việt.
- Mô tả Perk: tiếng Việt.
- Hội thoại NPC: tiếng Anh.

Điều này gây thiếu nhất quán và khiến người chơi khó tiếp cận thông tin.

### Giải pháp đề xuất

- **Thống nhất tiếng Anh làm ngôn ngữ mặc định** trên toàn bộ giao diện hiện tại.
- Chuyển tên và mô tả Perk sang tiếng Anh, đồng bộ giữa Mage Shop, Perk Selection và HUD.
- Giữ nguyên ID nội bộ và hiệu ứng Perk; chỉ thay đổi văn bản hiển thị.
- Sử dụng chung một bộ thuật ngữ cho HP, Armor, Damage, Cooldown, Perk và Equipment.
- Nếu bổ sung tiếng Việt về sau, sử dụng hệ thống localization để người chơi chọn ngôn ngữ, thay vì trộn hai ngôn ngữ trong cùng giao diện.

---

## 4. Kết quả mong muốn

- **[Lương Thơ](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/main/Scene/Character/LuongTho/luong_tho.gd):** Không còn duy trì chuỗi miễn nhiễm sát thương gần như liên tục khi đạt CDR tối đa.
- **[Doraemon](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/main/Scene/Character/Doraemon/doraemon.gd):** Không thể hồi HP và tích Power vô hạn bằng cách đứng chờ tại khu vực an toàn.
- **Enchant/Perk:** Không tạo ra những tổ hợp phá vỡ cơ chế phòng thủ và quản lý tài nguyên.
- **Shop:** Toàn bộ văn bản hiển thị thống nhất một ngôn ngữ.

**Source References:**

- [Lương Thơ](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/main/Scene/Character/LuongTho/luong_tho.gd)
- [Doraemon](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/main/Scene/Character/Doraemon/doraemon.gd)
- [[PerkDatabase](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/main/Scene/Perks/PerkDatabase.gd)](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/main/Scene/Perks/PerkDatabase.gd)
- [[MageShopUI](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/main/Scene/UI/Shop/MageShopUI.gd)](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/main/Scene/UI/Shop/MageShopUI.gd)
