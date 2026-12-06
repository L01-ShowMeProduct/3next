// Bộ câu tiếng Việt để đo độ chính xác của parser local.
// Thời điểm tham chiếu: 03/11/2026 14:00 giờ Việt Nam (thứ Ba).
// Kết quả mong đợi được viết tay theo cách hiểu của người Việt, không lấy từ đầu ra của parser.
// due: 'YYYY-MM-DD' = chỉ có ngày (hạn 23:59), 'YYYY-MM-DDTHH:mm' = có giờ, null = không có hạn.
const REFERENCE = '2026-11-03T07:00:00.000Z';

const cases = [
  { text: 'Mai nộp báo cáo', tasks: [{ due: '2026-11-04' }] },
  { text: 'Ngày mai 9h họp nhóm', tasks: [{ due: '2026-11-04T09:00' }] },
  { text: 'Hôm nay 18h gửi slide', tasks: [{ due: '2026-11-03T18:00' }] },
  { text: 'Thứ 6 nộp bài tập xác suất', tasks: [{ due: '2026-11-06' }] },
  { text: 'Chủ nhật dọn phòng', tasks: [{ due: '2026-11-08' }] },
  { text: 'Cuối tuần nộp bài assignment', tasks: [{ due: '2026-11-08' }] },
  { text: 'Thứ 2 tuần sau nộp bài', tasks: [{ due: '2026-11-09' }] },
  { text: 'Mua bút khi rảnh', tasks: [{ due: null }] },
  { text: 'Đọc sách không gấp trong 30 phút', tasks: [{ due: null, priority: 'low', minutes: 30 }] },
  { text: 'Nộp học phí 15/11', tasks: [{ due: '2026-11-15' }] },
  { text: 'Ngày kia nộp báo cáo', tasks: [{ due: '2026-11-05' }] },
  { text: 'Hôm nay trước 18h gửi slide, mai 9h họp nhóm, ngày kia nộp báo cáo, mua bút khi rảnh',
    tasks: [{ due: '2026-11-03T18:00' }, { due: '2026-11-04T09:00' }, { due: '2026-11-05' }, { due: null }] },
  { text: 'Mua sách, bút, giấy và vở', tasks: [{ due: null }] },
  { text: 'Mua sách và đọc tài liệu', tasks: [{ due: null }, { due: null }] },
  { text: 'Mai họp nhóm lúc 3 giờ chiều', tasks: [{ due: '2026-11-04T15:00' }] },
  { text: 'Gấp: nộp đồ án trước 17h hôm nay', tasks: [{ due: '2026-11-03T17:00', priority: 'high' }] },
  { text: 'Sáng mai 8h làm thí nghiệm', tasks: [{ due: '2026-11-04T08:00' }] },
  { text: 'Tối nay 20h học nhóm', tasks: [{ due: '2026-11-03T20:00' }] },
  { text: 'Thứ 5 thi giữa kỳ Giải tích', tasks: [{ due: '2026-11-05' }] },
  { text: 'ngay mai hop nhom luc 3 gio chieu', tasks: [{ due: '2026-11-04T15:00' }] },
  { text: 'Nop bai thu 6', tasks: [{ due: '2026-11-06' }] },
  { text: 'Ôn thi 2 tiếng', tasks: [{ due: null, minutes: 120 }] },
  { text: 'Mai nộp báo cáo, ngày 20/11 nộp đồ án', tasks: [{ due: '2026-11-04' }, { due: '2026-11-20' }] },
  { text: 'Thứ 4 họp CLB 19h', tasks: [{ due: '2026-11-04T19:00' }] },
  { text: 'Nộp bài lúc 23h59 ngày 10/11', tasks: [{ due: '2026-11-10T23:59' }] },
  { text: 'Quan trọng: họp thầy hướng dẫn thứ 3 tuần sau 10h', tasks: [{ due: '2026-11-10T10:00', priority: 'high' }] },
  { text: 'Chiều mai 14h30 gặp giảng viên', tasks: [{ due: '2026-11-04T14:30' }] },
  { text: 'Hạn nộp học bổng 30/11', tasks: [{ due: '2026-11-30' }] },
  { text: 'Mai đi khám, mốt đi chợ', tasks: [{ due: '2026-11-04' }, { due: '2026-11-05' }] },
  { text: 'Gọi mẹ lúc 7 giờ tối nay', tasks: [{ due: '2026-11-03T19:00' }] },
];

module.exports = { REFERENCE, cases };
