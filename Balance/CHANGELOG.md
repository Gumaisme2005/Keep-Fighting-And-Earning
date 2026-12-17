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

---

## [v1.1] — 2026-12-03

**Trạng thái:** Implemented — Merged vào `development`  
**Chi tiết:** [Issue #106](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/106) | [Pull Request #107](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/107)

Điều chỉnh cân bằng Lương Thơ, Doraemon và hệ thống Perk/Enchant, đồng thời thống nhất ngôn ngữ giao diện, gồm 4 thay đổi:

1. **Lương Thơ – White Moon:** Giảm miễn nhiễm toàn phần từ 12 giây xuống 2,5 giây đầu; 9,5 giây còn lại giảm 30% sát thương nhận vào. Tăng hồi chiêu Q từ 20 lên 24 giây, giữ nguyên các buff tấn công.

2. **Perk/Enchant:** Giới hạn giảm hồi chiêu riêng của White Moon ở mức 30% (hồi chiêu tối thiểu 16,8 giây), ngăn vòng lặp gần như bất tử khi kết hợp Đồng Hồ Cát Cổ. Giữ nguyên giới hạn CDR chung 60% và hiệu ứng của các Perk khác.

3. **Doraemon – Dorayaki:** Tăng hồi chiêu từ 12 lên 20 giây; bỏ khả năng nhận 40 Power miễn phí, chỉ giữ hồi 1 HP. Giới hạn 2 lần sử dụng mỗi tầng và không cho phép kích hoạt khi HP đầy. Giữ nguyên Gadget và Super.

4. **Thống nhất ngôn ngữ:** Chuyển tên và mô tả của 30 Perk sang tiếng Anh; chuẩn hóa độ hiếm, giao diện chọn Perk và nội dung liên quan trong Mage Shop/HUD. Không thay đổi ID hoặc hiệu ứng của Perk.

---

## [v1.2] — 2026-12-06

**Trạng thái:** Proposed — Chưa triển khai  
**Chi tiết:** [Pull Request #111](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/111)

Đề xuất cân bằng nhân vật mới **Ada Wong**, tập trung giảm khả năng spam đòn đánh thường, hạn chế khống chế liên tục và điều chỉnh sức mạnh kỹ năng kết liễu, gồm 4 thay đổi:

1. **Basic Attack – Blacktail Pistol:** Tăng thời gian giữa các phát bắn từ 0,28 lên 0,40 giây, hạn chế spam đòn đánh thường liên tục nhưng vẫn giữ lối chơi sát thủ tầm xa.

2. **Fan Kick (RMB):** Tăng cooldown từ 3 lên 5 giây; giảm thời gian choáng từ 0,9 xuống 0,5 giây và khoảng cách đẩy lùi từ 36 xuống 24px. Giữ nguyên sát thương 2 lần đòn đánh thường.

3. **Khả năng miễn nhiễm sát thương:** Giới hạn thời gian miễn sát thương của Fan Kick còn 0,15 giây đầu thay vì khoảng 65% thời lượng animation, giảm khả năng né sát thương liên tục khi sử dụng kỹ năng.

4. **Takedown (Q):** Chỉ kết liễu quái thường khi HP còn tối đa 35%; nếu cao hơn, gây sát thương bằng 3 lần đòn đánh thường. Giảm sát thương lên Boss từ 50% xuống 20% HP tối đa, giới hạn 30 damage mỗi lần. Giữ cooldown 22 giây và trần CDR riêng 30%, đồng thời đảm bảo kỹ năng không bỏ qua cơ chế miễn nhiễm của Boss.

**Mục tiêu:** Giữ bản sắc sát thủ cơ động của Ada Wong, đồng thời hạn chế khả năng spam, khống chế và kết liễu mục tiêu quá dễ dàng. Các thông số trên cần được playtest trước khi áp dụng chính thức.

---

## [v1.3] — 2026-12-17

**Trạng thái:** Proposed — Chưa triển khai  
**Chi tiết:** GitHub Issue — Gorzak Attack Telegraph Rebalance

Đề xuất điều chỉnh độ khó của Boss **Gorzak**, tập trung rút ngắn thời gian cảnh báo trước các đòn tấn công (Attack Telegraph Duration), giúp boss tạo áp lực lớn hơn và khiến người chơi phải phản ứng nhanh hơn trong giao tranh.

Gồm 5 thay đổi:

1. **Ground Slam:** Giảm Telegraph Duration từ 1,20 xuống 0,80 giây, hạn chế thời gian người chơi có thể di chuyển khỏi vùng nguy hiểm trước khi đòn đánh xảy ra.

2. **Spin:** Giảm Telegraph Duration từ 0,50 xuống 0,35 giây, tăng áp lực và giảm thời gian phản ứng trước đòn Chém Xoáy.

3. **Thrust:** Giảm Telegraph Duration từ 0,375 xuống 0,25 giây, khiến đòn Đâm Rìu triển khai nhanh hơn và khó né tránh hơn.

4. **Rising / Wave:** Giữ nguyên Telegraph Duration ở mức 0,182 giây vì kỹ năng vốn đã có thời gian cảnh báo rất ngắn. Không tiếp tục giảm để tránh làm mất tính công bằng.

5. **Drop Attack:** Giảm Telegraph Duration từ 0,90 xuống 0,60 giây, tăng áp lực khi Gorzak thực hiện đòn đáp xuống.

**Mục tiêu:** Tăng độ khó của trận đấu bằng cách rút ngắn thời gian phản ứng của người chơi, giúp Gorzak trở nên nguy hiểm và khó né tránh hơn nhưng vẫn duy trì khả năng nhận biết và phản ứng trước các đòn đánh.

**Yêu cầu:** Giữ nguyên Telegraph của tất cả kỹ năng, đồng bộ thời điểm hiển thị cảnh báo với thời điểm kích hoạt sát thương. Không thay đổi Damage, Attack Range hoặc Cooldown. Các thông số đề xuất cần được playtest trước khi áp dụng chính thức.
