# frozen_string_literal: true

require_relative "test_helper"

class IcsTest < Minitest::Test
  def unfold_ics(raw)
    raw.gsub("\r\n ", "")
  end

  def assert_crlf_only(raw)
    refute_empty raw
    assert raw.end_with?("\r\n"), "File ICS phải kết thúc bằng CRLF"
    stripped = raw.gsub("\r\n", "")
    refute_includes stripped, "\n", "File ICS không được chứa LF trần (thiếu CR)"
    refute_includes stripped, "\r", "File ICS không được chứa CR trần (thiếu LF)"
  end

  def assert_folded_75_bytes_valid_utf8(raw)
    raw.split("\r\n").each_with_index do |line, idx|
      assert line.valid_encoding?, "Dòng #{idx + 1} bị cắt giữa ký tự UTF-8: #{line.inspect}"
      assert_operator line.bytesize, :<=, 75, "Dòng #{idx + 1} vượt quá 75 byte (#{line.bytesize} byte): #{line}"
    end
  end

  def test_fold_line_preserves_vietnamese_utf8_characters
    long_line = "SUMMARY:Thánh lễ kính trọng thể Các Thánh Tử Đạo Việt Nam — Giáo xứ Mẫu, phường Bình Minh, thành phố Thủ Đức"
    folded = LichXu::ICS.fold_line(long_line)

    assert_crlf_only("#{folded}\r\n")
    assert_folded_75_bytes_valid_utf8("#{folded}\r\n")
    assert_equal long_line, unfold_ics(folded)
  end

  def test_escape_text_escapes_commas_semicolons_and_backslashes
    escaped = LichXu::ICS.escape_text("Mồng Một Tết, cầu bình an; mẫu \\ thử\ndòng mới")
    assert_equal 'Mồng Một Tết\, cầu bình an\; mẫu \\\\ thử\ndòng mới', escaped
  end

  def test_feasts_ics_format_uids_and_all_day_events
    cal = LichXu::Calendar.new(2027)
    ics1 = LichXu::ICS.feasts(2027, cal.days)
    ics2 = LichXu::ICS.feasts(2027, cal.days)

    assert_equal ics1, ics2, "UID và nội dung file le-2027.ics phải cố định giữa các lần build"
    assert_crlf_only(ics1)
    assert_folded_75_bytes_valid_utf8(ics1)

    unfolded = unfold_ics(ics1)
    assert_includes unfolded, "BEGIN:VCALENDAR\r\n"
    assert_includes unfolded, "END:VCALENDAR\r\n"
    assert_includes unfolded, "DTSTART;VALUE=DATE:20270206\r\n"
    assert_includes unfolded, "DTEND;VALUE=DATE:20270207\r\n"
    assert_includes unfolded, "UID:le-2027-02-06-tet_1@lich-xu\r\n"
    # Dấu phẩy trong tên lễ phải được thoát
    assert_includes unfolded, 'SUMMARY:Mồng Một Tết\, cầu bình an cho năm mới'
  end

  def test_parish_ics_uses_real_rrule_exdate_vtimezone_and_stable_uid
    parish = LichXu::Parish.new(TestHelper.parish_data)
    ics1 = LichXu::ICS.parish(parish)
    ics2 = LichXu::ICS.parish(parish)

    assert_equal ics1, ics2, "UID và nội dung sinh-hoat.ics phải cố định giữa các lần build"
    assert_crlf_only(ics1)
    assert_folded_75_bytes_valid_utf8(ics1)

    unfolded = unfold_ics(ics1)
    assert_includes unfolded, "BEGIN:VTIMEZONE\r\n"
    assert_includes unfolded, "TZID:Asia/Ho_Chi_Minh\r\n"
    assert_includes unfolded, "TZOFFSETFROM:+0700\r\n"
    assert_includes unfolded, "TZOFFSETTO:+0700\r\n"
    assert_includes unfolded, "UID:sinh-hoat-le-sang@lich-xu\r\n"
    assert_includes unfolded, "RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR,SA\r\n"
    assert_includes unfolded, "EXDATE;TZID=Asia/Ho_Chi_Minh:20270325T050000,20270326T050000,20270327T050000\r\n"
    assert_includes unfolded, "RRULE:FREQ=MONTHLY;BYDAY=1TH\r\n"
    assert_includes unfolded, "UID:sinh-hoat-giao-thua@lich-xu\r\n"
  end
end
