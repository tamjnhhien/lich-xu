# frozen_string_literal: true

require "date"
require "erb"
require "fileutils"
require "json"
require_relative "calendar"
require_relative "parish"
require_relative "ics"

module LichXu
  # Sinh toàn bộ trang tĩnh HTML, CSS và ICS vào thư mục xuất (dist/).
  class Site
    ROOT = File.expand_path("..", __dir__)
    TEMPLATES_DIR = File.join(ROOT, "web", "templates")
    STYLE_PATH = File.join(ROOT, "web", "style.css")

    MONTH_NAMES = [
      "", "Tháng Một", "Tháng Hai", "Tháng Ba", "Tháng Tư", "Tháng Năm", "Tháng Sáu",
      "Tháng Bảy", "Tháng Tám", "Tháng Chín", "Tháng Mười", "Tháng Mười Một", "Tháng Mười Hai"
    ].freeze

    LUNAR_MONTH_NAMES = [
      "", "Giêng", "Hai", "Ba", "Tư", "Năm", "Sáu", "Bảy", "Tám", "Chín", "Mười", "Mười Một", "Chạp"
    ].freeze

    # Màu chữ trên giấy kem #fbf7ec (đều đạt tương phản >= 4.5:1; áo trắng dùng vàng sẫm).
    COLOR_HEX = {
      "WHITE" => "#875f08",
      "GREEN" => "#2c6639",
      "RED" => "#b0281e",
      "PURPLE" => "#6b2a7a",
      "ROSE" => "#a83e60"
    }.freeze

    VESTMENT_VI = {
      "WHITE" => "trắng",
      "GREEN" => "xanh",
      "RED" => "đỏ",
      "PURPLE" => "tím",
      "ROSE" => "hồng"
    }.freeze

    RANK_VI = {
      "SOLEMNITY" => "Lễ trọng",
      "FEAST" => "Lễ kính",
      "MEMORIAL" => "Lễ nhớ",
      "TRIDUUM" => "Tam Nhật Vượt Qua"
    }.freeze

    NOTABLE_RANKS = %w[SOLEMNITY FEAST HOLY TET TRIDUUM COMMEMORATION].freeze

    # Tạo đường dẫn SVG huy hiệu các mùa phụng vụ (giữ đúng hình vẽ trong docs/design/mau.html).
    def self.polar(radius, angle, cx = 50.0, cy = 50.0)
      format("%.1f %.1f", cx + radius * Math.cos(angle), cy + radius * Math.sin(angle))
    end

    def self.rotate_path(count)
      (0...count).map { |i| yield((i.to_f / count) * Math::PI * 2 - Math::PI / 2) }.join
    end

    EMBLEMS = {
      "TET" => (
        rotate_path(5) do |a|
          "M#{polar(9, a)}C#{polar(30, a - 0.75)} #{polar(46, a - 0.42)} #{polar(42, a)}" \
            "C#{polar(46, a + 0.42)} #{polar(30, a + 0.75)} #{polar(9, a)}"
        end +
        rotate_path(5) { |a| "M#{polar(4, a + 0.63)}L#{polar(17, a + 0.63)}" } +
        "M46 50a4 4 0 1 0 8 0a4 4 0 1 0-8 0"
      ),
      "LENT" => (
        [0, 1].map do |k|
          pts = (0..72).map do |i|
            polar(30 + 4.5 * Math.sin(i / 72.0 * Math::PI * 12 + k * Math::PI), i / 72.0 * Math::PI * 2)
          end
          "M#{pts.join('L')}"
        end.join +
        rotate_path(12) { |a| "M#{polar(32, a)}L#{polar(44, a + 0.2)}" } +
        rotate_path(8) { |a| "M#{polar(27, a + 0.3)}L#{polar(17, a + 0.12)}" }
      ),
      "EASTER" => "M8 76H92M22 76A28 28 0 0 1 78 76M50 36V14M42 22H58M24 48L14 38M76 48L86 38M14 64L4 60M86 64L96 60",
      "CHRISTMAS" => "M50 4L57 41L94 50L57 59L50 96L43 59L6 50L43 41ZM28 28L40 40M72 28L60 40M28 72L40 60M72 72L60 60",
      "ADVENT" => "M14 80H86M24 80V46M41 80V40M58 80V46M76 80V52M24 36c-6-7 0-11 0-16c5 6 6 11 0 16M41 30c-6-7 0-11 0-16c5 6 6 11 0 16",
      "ORDINARY" => (
        "M50 96V30" +
        [34, 50, 66].map do |y|
          "M50 #{y + 8}C34 #{y + 6} 28 #{y - 6} 30 #{y - 14}C44 #{y - 12} 50 #{y - 2} 50 #{y + 8}" \
            "C66 #{y + 6} 72 #{y - 6} 70 #{y - 14}C56 #{y - 12} 50 #{y - 2} 50 #{y + 8}"
        end.join +
        "M50 28C42 20 44 10 50 4C56 10 58 20 50 28"
      ),
      "RED" => (
        "M22 94C40 70 52 44 78 8" +
        [[34, 76], [43, 62], [52, 47], [61, 33]].map do |x, y|
          "M#{x} #{y}C#{x - 16} #{y - 2} #{x - 24} #{y - 12} #{x - 24} #{y - 20}" \
            "M#{x} #{y}C#{x + 14} #{y + 6} #{x + 26} #{y + 2} #{x + 32} #{y - 6}"
        end.join
      )
    }.freeze

    def initialize(today:, out_dir:, fixed_feasts: nil, parish_data: nil, years: nil)
      @today = today.is_a?(Date) ? today : Date.iso8601(today.to_s)
      @out_dir = out_dir
      @years = (years || [@today.year, @today.year + 1]).sort.uniq
      @parish = Parish.new(parish_data)
      @calendars = @years.each_with_object({}) do |y, h|
        h[y] = Calendar.new(y, fixed_feasts: fixed_feasts)
      end
      @all_days = @years.flat_map { |y| @calendars[y].days }
      @day_template = ERB.new(File.read(File.join(TEMPLATES_DIR, "day.html.erb"), encoding: "UTF-8"), trim_mode: "-")
      @month_template = ERB.new(File.read(File.join(TEMPLATES_DIR, "month.html.erb"), encoding: "UTF-8"), trim_mode: "-")
    end

    def build
      FileUtils.mkdir_p(@out_dir)
      FileUtils.cp(STYLE_PATH, File.join(@out_dir, "style.css"))

      @years.each do |y|
        File.binwrite(
          File.join(@out_dir, "le-#{y}.ics"),
          ICS.feasts(y, @calendars[y].days, parish_name: @parish.name)
        )
      end
      File.binwrite(File.join(@out_dir, "sinh-hoat.ics"), ICS.parish(@parish))

      render_all_days
      render_all_months
    end

    private

    def h(text)
      ERB::Util.html_escape(text.to_s)
    end

    def render_all_days
      today_iso = @today.iso8601
      @all_days.each_with_index do |day, idx|
        prev_day = idx > 0 ? @all_days[idx - 1] : nil
        next_day = @all_days[idx + 1]

        d = Date.iso8601(day.date)
        dir = File.join(@out_dir, format("%04d", d.year), format("%02d", d.month), format("%02d", d.day))
        FileUtils.mkdir_p(dir)

        html = render_day_page(day, idx, prev_day, next_day, root_prefix: "../../../", is_root_index: false)
        File.write(File.join(dir, "index.html"), html, encoding: "UTF-8")

        if day.date == today_iso
          root_html = render_day_page(day, idx, prev_day, next_day, root_prefix: "./", is_root_index: true)
          File.write(File.join(@out_dir, "index.html"), root_html, encoding: "UTF-8")
        end
      end
    end

    def render_day_page(day, idx, prev_day, next_day, root_prefix:, is_root_index:)
      date = Date.iso8601(day.date)
      day_number = date.day
      notes = notes_for(day)
      agenda = @parish.agenda(date)
      grouped_shortages = group_shortages(@parish.shortages(date))
      duty_items = format_duties(agenda)
      upcoming = upcoming_feasts(idx)
      parish_name = @parish.name
      today_iso = @today.iso8601
      years_json = JSON.generate(@years)

      @day_template.result(binding)
    end

    def render_all_months
      months = @years.flat_map { |y| (1..12).map { |m| [y, m] } }
      days_by_ym = @all_days.group_by { |day| day.date[0, 7] }

      months.each_with_index do |(year, month), idx|
        prev_month = idx > 0 ? months[idx - 1] : nil
        next_month = months[idx + 1]
        ym = format("%04d-%02d", year, month)
        month_days = days_by_ym.fetch(ym)
        first_date = Date.iso8601(month_days.first.date)
        leading_blanks = first_date.wday
        weekdays = Calendar::THU
        parish_name = @parish.name
        root_prefix = "../../"

        first_lunar = month_days.first.lunar
        month_lunar_header = "từ #{lunar_day_label(first_lunar).downcase} #{lunar_month_label(first_lunar)} năm #{first_lunar.year}"

        return_day_iso = if @today.year == year && @today.month == month
                           @today.iso8601
                         else
                           month_days.first.date
                         end

        cells = month_days.map do |day|
          d = Date.iso8601(day.date)
          notable = notable_day?(day)
          classes = ["o"]
          classes << "co-le" if notable
          classes << "hom-nay" if day.date == @today.iso8601

          title = if notable || day.rank == "MEMORIAL" || d.wday == 0
                    day.title
                  else
                    ""
                  end

          lunar_short = day.lunar.day == 1 ? "1/#{day.lunar.month}" : day.lunar.day.to_s
          one_offs = @parish.one_off_agenda(d)

          {
            day: day,
            day_num: d.day,
            classes: classes.join(" "),
            lunar_short: lunar_short,
            title: title,
            bold: notable,
            one_offs: one_offs,
            aria: "#{weekday_name(d)} #{day_short_vn(day.date)}, #{day.title}"
          }
        end

        dir = File.join(@out_dir, format("%04d", year), format("%02d", month))
        FileUtils.mkdir_p(dir)
        html = @month_template.result(binding)
        File.write(File.join(dir, "index.html"), html, encoding: "UTF-8")
      end
    end

    def notable_day?(day)
      NOTABLE_RANKS.include?(day.rank)
    end

    def upcoming_feasts(idx)
      results = []
      ((idx + 1)...@all_days.length).each do |j|
        cand = @all_days[j]
        next unless (notable_day?(cand) && !cand.title.include?("Bát Nhật")) || cand.title == "Chúa Nhật Lễ Lá"

        results << { day: cand, date: Date.iso8601(cand.date), days_left: j - idx }
        break if results.length == 3
      end
      results
    end

    def group_shortages(shortages)
      grouped = {}
      shortages.each do |s|
        key = [s.daysLeft, s.title, s.start]
        grouped[key] ||= { days_left: s.daysLeft, title: s.title, start: s.start, needs: [] }
        grouped[key][:needs] << "#{s.missing} #{s.role.downcase}"
      end
      grouped.values
    end

    def format_duties(agenda)
      agenda.reject { |g| g.roles.empty? }.map do |g|
        summary = g.roles.map do |r|
          detail = if r.people.any?
                     r.have < r.need ? "#{r.people.join(', ')} (#{r.have}/#{r.need})" : r.people.join(", ")
                   else
                     "#{r.have}/#{r.need}"
                   end
          "#{r.role}: #{detail}"
        end.join(". ")
        { title: g.title, start: g.start, summary: summary }
      end
    end

    def subtitle_for(day)
      parts = []
      parts << RANK_VI[day.rank] if RANK_VI.key?(day.rank)
      if day.title != day.label
        parts << day.label
      elsif day.rank != "TRIDUUM"
        parts << SEASONS.fetch(day.season).name
      end
      parts << "áo lễ #{VESTMENT_VI.fetch(day.color)}"
      text = parts.join(", ")
      "#{text[0].upcase}#{text[1..]}."
    end

    def notes_for(day)
      notes = []
      notes << "Hôm nay giữ chay và kiêng thịt." if day.fast
      notes << "Dời từ ngày #{day_short_vn(day.movedFrom)}." if day.movedFrom
      day.impeded.each do |imp|
        notes << if imp.movedTo
                   "#{imp.name} dời sang ngày #{day_short_vn(imp.movedTo)}."
                 else
                   "#{imp.name}: năm nay không mừng, vì trùng ngày."
                 end
      end
      day.alsoOptional.each do |opt|
        notes << "Có thể nhớ #{opt.name}."
      end
      notes
    end

    def emblem_path(day)
      return EMBLEMS["TET"] if day.rank == "TET"
      return EMBLEMS["RED"] if day.color == "RED"

      EMBLEMS.fetch(day.season)
    end

    def color_hex(color)
      COLOR_HEX.fetch(color)
    end

    def month_name(month)
      MONTH_NAMES.fetch(month)
    end

    def weekday_name(date)
      Calendar::THU.fetch(date.wday)
    end

    def day_short_vn(iso)
      d = Date.iso8601(iso)
      "#{d.day}/#{d.month}"
    end

    def lunar_day_label(lunar)
      return "Rằm" if lunar.day == 15
      return "Mồng #{lunar.day}" if lunar.day <= 10

      lunar.day.to_s
    end

    def lunar_month_label(lunar)
      "tháng #{LUNAR_MONTH_NAMES.fetch(lunar.month)}#{lunar.leap ? ' nhuận' : ''}"
    end

    def lunar_highlight?(lunar)
      lunar.day == 1 || lunar.day == 15
    end

    def when_label(days_left)
      case days_left
      when 0 then "Hôm nay"
      when 1 then "Ngày mai"
      else "Còn #{days_left} ngày"
      end
    end

    def day_href(iso, root_prefix)
      "#{root_prefix}#{iso.tr('-', '/')}/"
    end

    def month_href(year, month, root_prefix)
      format("%s%04d/%02d/", root_prefix, year, month)
    end
  end
end
