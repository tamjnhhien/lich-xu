# frozen_string_literal: true

require_relative "test_helper"

class BusinessRulesTest < Minitest::Test
  # =========================================================================
  # Luật 1: Lễ Phục Sinh kéo theo ngày của mọi lễ di động
  # =========================================================================
  define_method(:"test_Lễ Phục Sinh kéo theo ngày của mọi lễ di động (ca đúng)") do
    cal2027 = LichXu::Calendar.new(2027)
    easter = LichXu.easter(2027) # 2027-03-28
    by_date = cal2027.days.each_with_object({}) { |d, h| h[d.date] = d }

    assert_equal "2027-03-28", easter.iso8601
    assert_equal "Thứ Tư Lễ Tro", by_date[(easter - 46).iso8601].title
    assert_equal "Chúa Nhật Lễ Lá", by_date[(easter - 7).iso8601].title
    assert_equal "thang_thien", by_date[(easter + 42).iso8601].key
    assert_equal "hien_xuong", by_date[(easter + 49).iso8601].key
    assert_equal "me_hoi_thanh", by_date[(easter + 50).iso8601].key
    assert_equal "ba_ngoi", by_date[(easter + 56).iso8601].key
    assert_equal "minh_mau_thanh", by_date[(easter + 63).iso8601].key
    assert_equal "thanh_tam", by_date[(easter + 68).iso8601].key
    assert_equal "trai_tim_duc_me", by_date[(easter + 69).iso8601].key

    # Năm 2028 Phục Sinh lùi 19 ngày sang 2028-04-16 → Hiện Xuống cũng dịch đúng 19 ngày
    easter2028 = LichXu.easter(2028)
    by_date_2028 = LichXu::Calendar.new(2028).days.each_with_object({}) { |d, h| h[d.date] = d }
    assert_equal "hien_xuong", by_date_2028[(easter2028 + 49).iso8601].key
  end

  define_method(:"test_Lễ Phục Sinh kéo theo ngày của mọi lễ di động (ca cố tình vi phạm)") do
    # Cố tình gắn sai mốc Phục Sinh cho năm 2028 (lấy ngày Phục Sinh 2027 thay vì 2028):
    # lễ Hiện Xuống năm 2028 KHÔNG được đứng yên ở ngày 16/5 (2027 + 49),
    # và bộ kiểm tra bất biến lễ di động phải báo lỗi nếu đối chiếu với ngày Phục Sinh sai.
    days2028 = LichXu::Calendar.new(2028).days
    may16 = days2028.find { |d| d.date == "2028-05-16" }
    refute_equal "hien_xuong", may16.key, "Hiện Xuống không được cố định ở ngày năm trước"

    wrong_easter = Date.new(2028, 3, 28)
    assert_raises(LichXu::Calendar::RuleViolationError) do
      LichXu::Calendar.verify_movable_feasts!(days2028, wrong_easter)
    end
  end

  # =========================================================================
  # Luật 2: Hai lễ trùng ngày thì bậc cao hơn thắng
  # =========================================================================
  define_method(:"test_Hai lễ trùng ngày thì bậc cao hơn thắng (ca đúng)") do
    days2027 = LichXu::Calendar.new(2027).days
    by_date = days2027.each_with_object({}) { |d, h| h[d.date] = d }

    # Mồng Một Tết (mức 4) thắng lễ nhớ Thánh Phaolô Miki (mức 11)
    tet1 = by_date["2027-02-06"]
    assert_equal "tet_1", tet1.key
    assert_equal "TET", tet1.rank
    assert_includes tet1.impeded.map(&:key), "phaolo_miki"

    # Thứ Năm Tuần Thánh (mức 2) thắng Lễ Truyền Tin (mức 3), Lễ Truyền Tin dời sang 2027-04-05
    holy_thu = by_date["2027-03-25"]
    assert_equal "Thứ Năm Tuần Thánh", holy_thu.title
    assert_equal "HOLY", holy_thu.rank
    truyen_tin_imp = holy_thu.impeded.find { |i| i.key == "truyen_tin" }
    refute_nil truyen_tin_imp
    assert_equal "2027-04-05", truyen_tin_imp.movedTo
  end

  define_method(:"test_Hai lễ trùng ngày thì bậc cao hơn thắng (ca cố tình vi phạm)") do
    # Cố tình chèn một lễ nhớ (mức 11) trùng ngày lễ trọng Giáng Sinh (mức 2)
    # và một lễ trọng riêng (mức 4) trùng Thứ Sáu Tuần Thánh (mức 1): bậc thấp KHÔNG ĐƯỢC thắng.
    custom_fixed = TestHelper.fixed_data + [
      { "day" => "12-25", "key" => "le_nho_chen_ngang", "rank" => "MEMORIAL", "color" => "WHITE", "name" => "Lễ nhớ thử nghiệm" },
      { "day" => "03-26", "key" => "le_trong_chen_ngang", "rank" => "SOLEMNITY", "color" => "WHITE", "proper" => true, "name" => "Lễ trọng thử nghiệm" }
    ]
    by_date = LichXu::Calendar.new(2027, fixed_feasts: custom_fixed).days.each_with_object({}) { |d, h| h[d.date] = d }

    xmas = by_date["2027-12-25"]
    refute_equal "le_nho_chen_ngang", xmas.key, "Lễ nhớ không được thắng lễ trọng Giáng Sinh"
    assert_equal "giang_sinh", xmas.key
    assert_includes xmas.impeded.map(&:key), "le_nho_chen_ngang"

    good_fri = by_date["2027-03-26"]
    refute_equal "le_trong_chen_ngang", good_fri.key, "Lễ trọng riêng không được thắng Thứ Sáu Tuần Thánh"
    assert_equal "TRIDUUM", good_fri.rank
    assert_includes good_fri.impeded.map(&:key), "le_trong_chen_ngang"
  end

  # =========================================================================
  # Luật 3: Ca trực thiếu người phải hiện rõ trước ba ngày
  # =========================================================================
  define_method(:"test_Ca trực thiếu người phải hiện rõ trước ba ngày (ca đúng)") do
    parish = LichXu::Parish.new(TestHelper.parish_data)

    # Ngày 2027-02-07 có Lễ Chúa Nhật sáng thiếu 1 Đọc sách, 4 Ca đoàn.
    # Vào ngày 2027-02-04 (trước đúng 3 ngày), hai ca thiếu này phải hiện rõ với daysLeft = 3.
    shortages = parish.shortages(Date.new(2027, 2, 4))
    assert_equal 2, shortages.size
    assert shortages.all? { |s| s.date == "2027-02-07" && s.daysLeft == 3 }
    assert_equal({ "Đọc sách" => 1, "Ca đoàn" => 4 }, shortages.each_with_object({}) { |s, h| h[s.role] = s.missing })
  end

  define_method(:"test_Ca trực thiếu người phải hiện rõ trước ba ngày (ca cố tình vi phạm)") do
    parish = LichXu::Parish.new(TestHelper.parish_data)

    # Trước 4 ngày (2027-02-03), ca thiếu của ngày 2027-02-07 CHƯA nằm trong cửa sổ 3 ngày.
    too_early = parish.shortages(Date.new(2027, 2, 3))
    refute too_early.any? { |s| s.date == "2027-02-07" }, "Không được báo sớm vượt quá ngưỡng 3 ngày"

    # Ca đã đủ hoặc dư người (Lễ Tân niên 2027-02-06: Đọc sách 2/2, Ca đoàn 15/12, Giúp lễ 4/4) không được báo thiếu.
    on_tet1 = parish.shortages(Date.new(2027, 2, 6))
    refute on_tet1.any? { |s| s.id == "tet-1" }, "Ca đủ người không được báo thiếu"
  end

  # =========================================================================
  # RRULE lạ phải báo lỗi, không lặng lẽ bỏ qua
  # =========================================================================
  def test_unknown_rrule_raises_error
    bad_rules = [
      "FREQ=YEARLY;BYMONTH=1;BYMONTHDAY=1",
      "FREQ=WEEKLY;INTERVAL=2;BYDAY=SU",
      "FREQ=MONTHLY;BYMONTHDAY=15",
      "FREQ=HOURLY",
      "FREQ=WEEKLY;BYDAY=XX",
      "FREQ=MONTHLY;BYDAY=0TH",
      "NOT_AN_RRULE"
    ]

    bad_rules.each do |rrule|
      data = {
        "parish" => "Giáo xứ Thử",
        "timezone" => "Asia/Ho_Chi_Minh",
        "gatherings" => [
          { "id" => "bad", "title" => "Lịch lỗi", "start" => "08:00", "minutes" => 30,
            "place" => "Nhà thờ", "from" => "2027-01-01", "rrule" => rrule }
        ],
        "signups" => {}
      }
      assert_raises(LichXu::UnsupportedRruleError, "RRULE lạ #{rrule.inspect} phải báo lỗi") do
        LichXu::Parish.new(data)
      end
    end
  end

  # =========================================================================
  # Lõi không gọi Date.today hay Time.now
  # =========================================================================
  def test_core_never_reads_system_clock
    Dir.glob(File.join(TestHelper::ROOT, "core", "**", "*.rb")).each do |path|
      src = File.read(path, encoding: "UTF-8")
      refute_match(/\bDate\.today\b/, src, "#{path} không được gọi Date.today")
      refute_match(/\bTime\.now\b/, src, "#{path} không được gọi Time.now")
      refute_match(/\bDateTime\.now\b/, src, "#{path} không được gọi DateTime.now")
    end
  end

  # =========================================================================
  # Mọi chữ từ YAML đưa vào HTML đều phải thoát ký tự
  # =========================================================================
  def test_yaml_text_is_html_escaped_in_output
    payload = %(<script>alert("xss")</script> & 'nháy')
    parish_data = TestHelper.parish_data
    parish_data["parish"] = payload
    parish_data["gatherings"].first["title"] = payload
    parish_data["gatherings"].first["place"] = payload
    parish_data["signups"]["2027-02-06"]["tet-1"]["Đọc sách"] = [payload]

    fixed_data = TestHelper.fixed_data.map(&:dup)
    fixed_data.find { |f| f["key"] == "phaolo_miki" }["name"] = payload

    Dir.mktmpdir do |dir|
      site = LichXu::Site.new(
        today: Date.new(2027, 2, 6),
        out_dir: dir,
        fixed_feasts: fixed_data,
        parish_data: parish_data,
        years: [2027]
      )
      site.build

      day_html = File.read(File.join(dir, "2027", "02", "06", "index.html"), encoding: "UTF-8")
      month_html = File.read(File.join(dir, "2027", "02", "index.html"), encoding: "UTF-8")

      refute_includes day_html, "<script>alert", "HTML tờ ngày không được chứa thẻ script thô từ YAML"
      refute_includes month_html, "<script>alert", "HTML tờ tháng không được chứa thẻ script thô từ YAML"
      assert_includes day_html, "&lt;script&gt;alert(&quot;xss&quot;)&lt;/script&gt; &amp; &#39;nháy&#39;"
    end
  end

  # =========================================================================
  # Build hai lần cùng --today ra kết quả giống hệt nhau
  # =========================================================================
  def test_build_is_deterministic_for_same_today
    Dir.mktmpdir do |dir1|
      Dir.mktmpdir do |dir2|
        LichXu::Site.new(today: Date.new(2027, 2, 6), out_dir: dir1, years: [2027]).build
        LichXu::Site.new(today: Date.new(2027, 2, 6), out_dir: dir2, years: [2027]).build

        files1 = Dir.glob("**/*", base: dir1).select { |p| File.file?(File.join(dir1, p)) }.sort
        files2 = Dir.glob("**/*", base: dir2).select { |p| File.file?(File.join(dir2, p)) }.sort
        assert_equal files1, files2, "Danh sách file xuất ra giữa hai lần build phải giống hệt"

        files1.each do |rel|
          b1 = File.binread(File.join(dir1, rel))
          b2 = File.binread(File.join(dir2, rel))
          assert_equal b1, b2, "Nội dung #{rel} khác nhau giữa hai lần build"
        end
      end
    end
  end

  # =========================================================================
  # Ngày đầu và ngày cuối không có liên kết chết; chân trang đúng quy định
  # =========================================================================
  def test_boundary_days_have_no_dead_links_and_footer_disclaimer
    Dir.mktmpdir do |dir|
      LichXu::Site.new(today: Date.new(2027, 2, 6), out_dir: dir, years: [2027, 2028]).build

      first_day = File.read(File.join(dir, "2027", "01", "01", "index.html"), encoding: "UTF-8")
      last_day = File.read(File.join(dir, "2028", "12", "31", "index.html"), encoding: "UTF-8")

      refute_includes first_day, "2026/12/31", "Ngày đầu tiên không được trỏ sang ngày không tồn tại"
      refute_includes last_day, "2029/01/01", "Ngày cuối cùng không được trỏ sang ngày không tồn tại"
      refute_match(/class="goc"/, last_day, "Ngày cuối cùng không được có góc xé tờ chết")

      disclaimer = "Khi khác với lịch của giáo phận, xin theo lịch giáo phận."
      assert_includes first_day, disclaimer
      assert_includes File.read(File.join(dir, "2027", "02", "index.html"), encoding: "UTF-8"), disclaimer
    end
  end

  def test_works_without_javascript_and_keeps_scripts_minimal
    Dir.mktmpdir do |dir|
      LichXu::Site.new(today: Date.new(2027, 2, 6), out_dir: dir, years: [2027]).build

      root_html = File.read(File.join(dir, "index.html"), encoding: "UTF-8")
      day_html = File.read(File.join(dir, "2027", "02", "06", "index.html"), encoding: "UTF-8")
      month_html = File.read(File.join(dir, "2027", "02", "index.html"), encoding: "UTF-8")

      assert_includes day_html, 'class="btn-in js-print" hidden>'
      assert_includes month_html, 'class="link-btn js-print" hidden>'
      assert_includes day_html, '<a class="btn-xe" href="../../../2027/02/07/">'
      assert_equal 3, root_html.scan("<script>").length, "index.html chỉ được có 3 đoạn script nhỏ (chiều chuyển động + đổi ngày VN + nút in)"
      assert_equal 2, day_html.scan("<script>").length, "Trang ngày chỉ được có 2 đoạn script nhỏ (chiều chuyển động + nút in)"
      assert_equal 1, month_html.scan("<script>").length, "Trang tháng chỉ được có 1 đoạn script nhỏ cho nút in"
    end
  end
end
