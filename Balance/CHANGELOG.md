# Balance Changelog

## [v1.0] — 2026-11-09

**Trạng thái:** Proposed 
**Chi tiết:** [`proposals/balance-v1.0_2026-11-09.md`](proposals/balance-v1.0_2026-11-09.md)

Đề xuất cân bằng cho tầng 1–6, gồm 5 thay đổi:

1. **Potion:** bỏ phần lớn máu tối đa vĩnh viễn (trần +4 mỗi lượt chơi), thêm cooldown 8 giây, giới hạn mang 4 potion, giảm tỉ lệ rơi.
2. **Thorns và nổ giáp:** chỉ kích hoạt khi mất máu thật, giảm sát thương phản, thêm cooldown, giới hạn số mục tiêu.
3. **Trang bị và bảng rơi:** giảm chỉ số Mythic, giảm tần suất rơi đồ, bỏ Mythic khỏi quái thường tầng 5–6.
4. **Đường cong quái:** tăng máu và sát thương quái theo tầng, thêm xuyên giáp từ tầng 4, giảm mật độ quái mỗi phòng.
5. **Perk và giáp:** đặt trần cho Cuồng Chiến, chí mạng, Chain Lightning và giáp, làm chậm hồi giáp.


## [v1.1] — 2026-12-03

**Trạng thái:** Implemented — Merged vào `development`  
**Chi tiết:** [Issue #106](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/106) | [Pull Request #107](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/107)

Điều chỉnh cân bằng Lương Thơ, Doraemon và hệ thống Perk/Enchant, đồng thời thống nhất ngôn ngữ giao diện, gồm 4 thay đổi:

1. **Lương Thơ – White Moon:** Giảm miễn nhiễm toàn phần từ 12 giây xuống 2,5 giây đầu; 9,5 giây còn lại giảm 30% sát thương nhận vào. Tăng hồi chiêu Q từ 20 lên 24 giây, giữ nguyên các buff tấn công.

2. **Perk/Enchant:** Giới hạn giảm hồi chiêu riêng của White Moon ở mức 30% (hồi chiêu tối thiểu 16,8 giây), ngăn vòng lặp gần như bất tử khi kết hợp Đồng Hồ Cát Cổ. Giữ nguyên giới hạn CDR chung 60% và hiệu ứng của các Perk khác.

3. **Doraemon – Dorayaki:** Tăng hồi chiêu từ 12 lên 20 giây; bỏ khả năng nhận 40 Power miễn phí, chỉ giữ hồi 1 HP. Giới hạn 2 lần sử dụng mỗi tầng và không cho phép kích hoạt khi HP đầy. Giữ nguyên Gadget và Super.

4. **Thống nhất ngôn ngữ:** Chuyển tên và mô tả của 30 Perk sang tiếng Anh; chuẩn hóa độ hiếm, giao diện chọn Perk và nội dung liên quan trong Mage Shop/HUD. Không thay đổi ID hoặc hiệu ứng của Perk.
