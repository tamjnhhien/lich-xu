# frozen_string_literal: true

require "date"
require "yaml"
require_relative "models"
require_relative "easter"
require_relative "lunar"

module LichXu
  class Calendar
    class RuleViolationError < StandardError; end

    DEFAULT_FIXED_PATH = File.expand_path("../data/le-co-dinh.yml", __dir__)

    ROMAN = [
      "", *%w[
        I II III IV V VI VII VIII IX X XI XII XIII XIV XV XVI XVII XVIII XIX XX
        XXI XXII XXIII XXIV XXV XXVI XXVII XXVIII XXIX XXX XXXI XXXII XXXIII XXXIV
      ]
    ].freeze

    THU = ["Chúa Nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"].freeze
    OCTAVE_ORDINALS = ["", "nhất", "hai", "ba", "tư", "năm", "sáu", "bảy"].freeze
    LORD_SOLEMNITIES = %w[thanh_tam minh_mau_thanh ba_ngoi kito_vua].freeze

    TET_NAMES = [
      "Mồng Một Tết, cầu bình an cho năm mới",
      "Mồng Hai Tết, kính nhớ tổ tiên và ông bà cha mẹ",
      "Mồng Ba Tết, thánh hóa công ăn việc làm"
    ].freeze

    BaseDay = Data.define(:season, :week, :label, :color, :priority)
    Entry = Struct.new(:date, :home, :key, :name, :rank, :color, :priority, :order)

    attr_reader :year

    def initialize(year, fixed_feasts: nil)
      @year = Integer(year)
      @fixed_feasts = fixed_feasts || self.class.load_fixed_feasts
    end

    def self.load_fixed_feasts(path = DEFAULT_FIXED_PATH)
      @cached_fixed ||= {}
      @cached_fixed[path] ||= YAML.safe_load_file(path).freeze
    end

    # Kiểm tra bất biến Luật 1: mọi lễ di động gắn với Phục Sinh phải rơi đúng độ lệch từ ngày Phục Sinh.
    def self.verify_movable_feasts!(days, easter_date)
      by_date = days.each_with_object({}) { |d, h| h[d.date] = d }
      offsets = {
        42 => "thang_thien",
        49 => "hien_xuong",
        50 => "me_hoi_thanh",
        56 => "ba_ngoi",
        63 => "minh_mau_thanh",
        68 => "thanh_tam",
        69 => "trai_tim_duc_me"
      }
      offsets.each do |delta, expected_key|
        target = (easter_date + delta).iso8601
        day = by_date[target]
        if day.nil? || day.key != expected_key
          raise RuleViolationError, "Lễ #{expected_key} phải nằm ở #{target} (Phục Sinh + #{delta}), thực tế: #{day&.key.inspect}"
        end
      end
      true
    end

    def days
      @days ||= build_days
    end

    private

    def sun_on_or_before(date)
      date - date.wday
    end

    def sun_on_or_after(date)
      date + ((-date.wday) % 7)
    end

    def compute_frame
      easter = Easter.compute(@year)
      xmas = Date.new(@year, 12, 25)
      epi = sun_on_or_after(Date.new(@year, 1, 2))
      bap = epi + (epi.day >= 7 ? 1 : 7)
      ash = easter - 46

      # Đặc ân của Tòa Thánh cho Việt Nam (1998): Lễ Tro trùng mồng 1, 2, 3 Tết thì dời sang mồng 4.
      real_ash = ash
      real_ash += 1 while LunarCalendar.tet_day(real_ash)

      {
        easter: easter,
        epi: epi,
        bap: bap,
        ash: ash,
        real_ash: real_ash,
        palm: easter - 7,
        pent: easter + 49,
        adv: sun_on_or_before(xmas - 1) - 21
      }
    end

    def weekday_of(date, f)
      w = date.wday
      thu = THU[w]
      sunday = (w == 0)

      if date >= f[:adv]
        xmas = Date.new(@year, 12, 25)
        if date >= xmas && sunday && date.day > 25
          return BaseDay.new(season: "CHRISTMAS", week: nil, label: "Chúa Nhật trong Tuần Bát Nhật Giáng Sinh", color: "WHITE", priority: 6)
        end
        if date >= xmas
          ord = OCTAVE_ORDINALS[date.day - 24]
          return BaseDay.new(season: "CHRISTMAS", week: nil, label: "Ngày thứ #{ord} trong Tuần Bát Nhật Giáng Sinh", color: "WHITE", priority: 9)
        end

        n = (date - f[:adv]).to_i / 7 + 1
        if sunday
          return BaseDay.new(season: "ADVENT", week: n, label: "Chúa Nhật #{ROMAN[n]} Mùa Vọng", color: n == 3 ? "ROSE" : "PURPLE", priority: 2)
        end
        if date.month == 12 && date.day >= 17
          return BaseDay.new(season: "ADVENT", week: n, label: "Ngày #{date.day} tháng 12", color: "PURPLE", priority: 9)
        end
        return BaseDay.new(season: "ADVENT", week: n, label: "#{thu} tuần #{ROMAN[n]} Mùa Vọng", color: "PURPLE", priority: 13)
      end

      if date == f[:epi]
        return BaseDay.new(season: "CHRISTMAS", week: nil, label: "Chúa Nhật Lễ Hiển Linh", color: "WHITE", priority: 6)
      end

      if date <= f[:bap]
        rel = date < f[:epi] ? "trước" : "sau"
        return BaseDay.new(season: "CHRISTMAS", week: nil, label: "#{thu} #{rel} Lễ Hiển Linh", color: "WHITE", priority: sunday ? 6 : 13)
      end

      if date >= f[:ash] && date < f[:easter]
        if date == f[:real_ash]
          label = date != f[:ash] ? "Lễ Tro" : "Thứ Tư Lễ Tro"
          return BaseDay.new(season: "LENT", week: 0, label: label, color: "PURPLE", priority: 2)
        end
        if date < f[:ash] + 4
          label = if date > f[:real_ash]
                    "#{thu} sau Lễ Tro"
                  elsif date == f[:ash]
                    "Thứ Tư Lễ Tro"
                  else
                    "#{thu} sau Thứ Tư Lễ Tro"
                  end
          return BaseDay.new(season: "LENT", week: 0, label: label, color: "PURPLE", priority: 9)
        end

        n = (date - f[:ash] - 4).to_i / 7 + 1
        if date == f[:palm]
          return BaseDay.new(season: "LENT", week: 6, label: "Chúa Nhật Lễ Lá", color: "RED", priority: 2)
        end
        if n == 6
          holy_color = { 4 => "WHITE", 5 => "RED", 6 => "WHITE" }.fetch(w, "PURPLE")
          return BaseDay.new(season: "LENT", week: 6, label: "#{thu} Tuần Thánh", color: holy_color, priority: w >= 5 ? 1 : 2)
        end
        if sunday
          return BaseDay.new(season: "LENT", week: n, label: "Chúa Nhật #{ROMAN[n]} Mùa Chay", color: n == 4 ? "ROSE" : "PURPLE", priority: 2)
        end
        return BaseDay.new(season: "LENT", week: n, label: "#{thu} tuần #{ROMAN[n]} Mùa Chay", color: "PURPLE", priority: 9)
      end

      if date >= f[:easter] && date <= f[:pent]
        n = (date - f[:easter]).to_i / 7 + 1
        if date == f[:easter]
          return BaseDay.new(season: "EASTER", week: 1, label: "Chúa Nhật Phục Sinh", color: "WHITE", priority: 1)
        end
        if n == 1
          return BaseDay.new(season: "EASTER", week: 1, label: "#{thu} trong Tuần Bát Nhật Phục Sinh", color: "WHITE", priority: 2)
        end
        if date == f[:pent]
          return BaseDay.new(season: "EASTER", week: n, label: "Chúa Nhật Hiện Xuống", color: "RED", priority: 2)
        end
        if sunday
          label = n == 2 ? "Chúa Nhật II Phục Sinh, kính Lòng Chúa Thương Xót" : "Chúa Nhật #{ROMAN[n]} Phục Sinh"
          return BaseDay.new(season: "EASTER", week: n, label: label, color: "WHITE", priority: 2)
        end
        return BaseDay.new(season: "EASTER", week: n, label: "#{thu} tuần #{ROMAN[n]} Phục Sinh", color: "WHITE", priority: 13)
      end

      n = if date < f[:ash]
            (sun_on_or_before(date) - sun_on_or_before(f[:bap])).to_i / 7 + 1
          else
            34 - (f[:adv] - 7 - sun_on_or_before(date)).to_i / 7
          end
      label = sunday ? "Chúa Nhật #{ROMAN[n]} Thường Niên" : "#{thu} tuần #{ROMAN[n]} Thường Niên"
      BaseDay.new(season: "ORDINARY", week: n, label: label, color: "GREEN", priority: sunday ? 6 : 13)
    end

    def build_celebrations(f)
      easter = f[:easter]
      list = []
      add = lambda do |date, key, name, rank, color, priority|
        list << Entry.new(date: date, home: date, key: key, name: name, rank: rank, color: color, priority: priority, order: list.length)
      end

      add.call(f[:epi], "hien_linh", "Chúa Hiển Linh", "SOLEMNITY", "WHITE", 2)
      add.call(f[:bap], "chiu_phep_rua", "Chúa Giêsu chịu phép rửa", "FEAST", "WHITE", 5)
      add.call(easter + 42, "thang_thien", "Chúa Thăng Thiên", "SOLEMNITY", "WHITE", 2)
      add.call(f[:pent], "hien_xuong", "Chúa Thánh Thần Hiện Xuống", "SOLEMNITY", "RED", 2)
      add.call(easter + 50, "me_hoi_thanh", "Đức Maria, Mẹ Hội Thánh", "MEMORIAL", "WHITE", 10)
      add.call(easter + 56, "ba_ngoi", "Chúa Ba Ngôi", "SOLEMNITY", "WHITE", 3)
      add.call(easter + 63, "minh_mau_thanh", "Mình và Máu Thánh Chúa Kitô", "SOLEMNITY", "WHITE", 3)
      add.call(easter + 68, "thanh_tam", "Thánh Tâm Chúa Giêsu", "SOLEMNITY", "WHITE", 3)
      add.call(easter + 69, "trai_tim_duc_me", "Trái Tim Vô Nhiễm Đức Mẹ", "MEMORIAL", "WHITE", 10)
      add.call(sun_on_or_after(Date.new(@year, 10, 1)), "man_coi", "Đức Mẹ Mân Côi", "SOLEMNITY", "WHITE", 4)
      add.call(f[:adv] - 14, "tu_dao_viet_nam_cn", "Kính trọng thể Các Thánh Tử Đạo Việt Nam", "SOLEMNITY", "RED", 4)
      add.call(f[:adv] - 7, "kito_vua", "Chúa Kitô Vua Vũ Trụ", "SOLEMNITY", "WHITE", 3)

      xmas = Date.new(@year, 12, 25)
      holy_family = xmas.wday == 0 ? Date.new(@year, 12, 30) : sun_on_or_after(xmas + 1)
      add.call(holy_family, "thanh_gia", "Thánh Gia: Chúa Giêsu, Đức Maria và thánh Giuse", "FEAST", "WHITE", 5)

      tet_window = (0...50).map { |k| Date.new(@year, 1, 15) + k }
      TET_NAMES.each_with_index do |name, idx|
        tet_date = tet_window.find { |d| LunarCalendar.tet_day(d) == idx + 1 }
        add.call(tet_date, "tet_#{idx + 1}", name, "TET", "WHITE", 4)
      end

      @fixed_feasts.each do |c|
        month, day = c.fetch("day").split("-").map(&:to_i)
        rank = c.fetch("rank")
        priority = fixed_priority(c.fetch("key"), rank, c["of_lord"], c["proper"])
        add.call(Date.new(@year, month, day), c.fetch("key"), c.fetch("name"), rank, c.fetch("color"), priority)
      end

      list
    end

    def fixed_priority(key, rank, of_lord, proper)
      return 2 if key == "giang_sinh"

      case rank
      when "SOLEMNITY" then proper ? 4 : 3
      when "COMMEMORATION" then 3
      when "FEAST" then of_lord ? 5 : (proper ? 8 : 7)
      when "MEMORIAL" then 11
      else raise ArgumentError, "Bậc lễ không hợp lệ: #{rank}"
      end
    end

    def resolve_moves!(celebrations, base_by_date, f)
      by_key = ->(k) { celebrations.find { |c| c.key == k } }

      # Ba ngoại lệ đặc thù phải xử lý trước quy tắc dời lễ trọng chung.
      giuse = by_key.call("giuse")
      if giuse && giuse.date >= f[:palm] && giuse.date < f[:easter]
        giuse.date = f[:palm] - 1
      end

      gioan = by_key.call("gioan_tay_gia")
      thanh_tam = by_key.call("thanh_tam")
      if gioan && thanh_tam && gioan.date == thanh_tam.date
        gioan.date -= 1
      end

      tu_dao = by_key.call("tu_dao_viet_nam")
      celebrations.delete(tu_dao) if tu_dao && tu_dao.date.wday == 0

      # Lễ trọng mức 3, 4 (trừ Tết) gặp ngày mạnh hơn thì dời sang ngày trống đầu tiên sau đó.
      movables = celebrations
        .select { |c| [3, 4].include?(c.priority) && %w[SOLEMNITY COMMEMORATION].include?(c.rank) }
        .sort_by { |c| [c.priority, c.date, c.order] }

      movables.each do |c|
        rivals = celebrations.select do |o|
          !o.equal?(c) && o.date == c.date && (
            o.priority < c.priority ||
            (o.priority == c.priority && LORD_SOLEMNITIES.include?(o.key) && !LORD_SOLEMNITIES.include?(c.key))
          )
        end

        next unless base_by_date[c.date].priority < c.priority || !rivals.empty?

        d = c.date + 1
        while strongest_priority_without(d, c, celebrations, base_by_date) <= 8
          d += 1
        end
        c.date = d
      end
    end

    def strongest_priority_without(date, excluded, celebrations, base_by_date)
      other_priorities = celebrations
        .select { |o| o.date == date && !o.equal?(excluded) }
        .map(&:priority)
      ([base_by_date[date].priority] + other_priorities).min
    end

    def build_days
      f = compute_frame
      total_days = Date.leap?(@year) ? 366 : 365
      dates = (0...total_days).map { |i| Date.new(@year, 1, 1) + i }
      base_by_date = dates.each_with_object({}) { |d, h| h[d] = weekday_of(d, f) }

      celebrations = build_celebrations(f)
      resolve_moves!(celebrations, base_by_date, f)

      by_date = celebrations.group_by(&:date)
      moved_from_home = celebrations.select { |c| c.home != c.date }.group_by(&:home)

      dates.map do |d|
        b = base_by_date[d]
        here = (by_date[d] || []).sort_by { |c| [c.priority, c.order] }
        # Cùng mức ưu tiên (ví dụ mức 2: Thăng Thiên và Chúa Nhật VII Phục Sinh) thì lễ trọng thắng.
        top = here.first && here.first.priority <= b.priority ? here.first : nil

        also = []
        impeded_here = []
        here.each do |c|
          next if c.equal?(top)

          if c.rank == "MEMORIAL" && b.priority == 9 && top.nil?
            also << Feast.new(key: c.key, name: c.name, rank: c.rank)
          else
            impeded_here << ImpededFeast.new(key: c.key, name: c.name, rank: c.rank, movedTo: nil)
          end
        end

        moved_out = (moved_from_home[d] || []).map do |c|
          ImpededFeast.new(key: c.key, name: c.name, rank: c.rank, movedTo: c.date.iso8601)
        end

        ash_moved = if d == f[:ash] && f[:ash] != f[:real_ash]
                      [ImpededFeast.new(key: "le_tro", name: "Lễ Tro", rank: "HOLY", movedTo: f[:real_ash].iso8601)]
                    else
                      []
                    end

        liturgical_year = d.year + (d >= f[:adv] ? 1 : 0)
        rank = compute_rank(d, b, top)
        moved_from = if top && top.home != d
                       top.home.iso8601
                     elsif d == f[:real_ash] && f[:real_ash] != f[:ash]
                       f[:ash].iso8601
                     end

        Day.new(
          date: d.iso8601,
          lunar: LunarCalendar.from_date(d),
          season: b.season,
          week: b.week,
          label: b.label,
          title: top ? top.name : b.label,
          key: top&.key,
          rank: rank,
          color: top ? top.color : b.color,
          sundayCycle: %w[C A B][liturgical_year % 3],
          weekdayCycle: liturgical_year.odd? ? "I" : "II",
          fast: d == f[:real_ash] || d == f[:easter] - 2,
          movedFrom: moved_from,
          alsoOptional: also,
          impeded: impeded_here + moved_out + ash_moved
        )
      end
    end

    def compute_rank(date, base_day, top)
      return top.rank if top

      if base_day.priority == 1 || base_day.label.include?("Bát Nhật Phục Sinh")
        return base_day.priority == 1 && base_day.label != "Chúa Nhật Phục Sinh" ? "TRIDUUM" : "SOLEMNITY"
      end

      if date.wday != 0 && base_day.priority == 2 && base_day.season == "LENT"
        return "HOLY"
      end

      date.wday == 0 ? "SUNDAY" : "WEEKDAY"
    end
  end
end
