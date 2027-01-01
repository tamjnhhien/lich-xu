# frozen_string_literal: true

require "date"
require_relative "models"

module LichXu
  # Âm lịch Việt Nam theo múi giờ UTC+7 (thuật toán Hồ Ngọc Đức).
  # Phải dùng múi giờ 7 chứ không dùng giờ Bắc Kinh (UTC+8), vì điểm sóc gần nửa đêm
  # có thể làm lệch ngày Mồng Một sang hai ngày dương lịch khác nhau.
  module LunarCalendar
    TZ = 7.0
    RAD = Math::PI / 180.0
    CAN = %w[Giáp Ất Bính Đinh Mậu Kỷ Canh Tân Nhâm Quý].freeze
    CHI = %w[Tý Sửu Dần Mão Thìn Tỵ Ngọ Mùi Thân Dậu Tuất Hợi].freeze

    def self.from_date(date)
      n = date.jd
      k = ((n - 2_415_021.076998695) / 29.530588853).floor
      month_start = new_moon(k + 1)
      month_start = new_moon(k) if month_start > n

      a11 = month11_start(date.year)
      b11 = a11
      if a11 >= month_start
        lunar_year = date.year
        a11 = month11_start(lunar_year - 1)
      else
        lunar_year = date.year + 1
        b11 = month11_start(date.year + 1)
      end

      diff = (month_start - a11) / 29
      lunar_month = diff + 11
      leap = false

      # Năm âm lịch có 13 tháng giữa hai tháng 11 thì tháng đầu tiên không chứa trung khí là tháng nhuận.
      if b11 - a11 > 365
        offset = leap_month_offset(a11)
        if diff >= offset
          lunar_month = diff + 10
          leap = (diff == offset)
        end
      end

      lunar_month -= 12 if lunar_month > 12
      lunar_year -= 1 if lunar_month >= 11 && diff < 4

      Lunar.new(
        day: n - month_start + 1,
        month: lunar_month,
        leap: leap,
        year: "#{CAN[(lunar_year + 6) % 10]} #{CHI[(lunar_year + 8) % 12]}"
      )
    end

    def self.tet_day(date)
      l = from_date(date)
      l.month == 1 && !l.leap && l.day <= 3 ? l.day : nil
    end

    def self.new_moon(k)
      t = k / 1236.85
      t2 = t * t
      t3 = t2 * t
      jd = 2_415_020.75933 + 29.53058868 * k + 0.0001178 * t2 - 0.000000155 * t3 +
           0.00033 * Math.sin((166.56 + 132.87 * t - 0.009173 * t2) * RAD)
      m = 359.2242 + 29.10535608 * k - 0.0000333 * t2 - 0.00000347 * t3
      p = 306.0253 + 385.81691806 * k + 0.0107306 * t2 + 0.00001236 * t3
      f = 21.2964 + 390.67050646 * k - 0.0016528 * t2 - 0.00000239 * t3

      sin_deg = ->(deg) { Math.sin(deg * RAD) }
      c = (0.1734 - 0.000393 * t) * sin_deg.call(m) +
          0.0021 * sin_deg.call(2 * m) -
          0.4068 * sin_deg.call(p) +
          0.0161 * sin_deg.call(2 * p) -
          0.0004 * sin_deg.call(3 * p) +
          0.0104 * sin_deg.call(2 * f) -
          0.0051 * sin_deg.call(m + p) -
          0.0074 * sin_deg.call(m - p) +
          0.0004 * sin_deg.call(2 * f + m) -
          0.0004 * sin_deg.call(2 * f - m) -
          0.0006 * sin_deg.call(2 * f + p) +
          0.0010 * sin_deg.call(2 * f - p) +
          0.0005 * sin_deg.call(2 * p + m)

      delta_t = if t < -11
                  0.001 + 0.000839 * t + 0.0002261 * t2 - 0.00000845 * t3 - 0.000000081 * t2 * t2
                else
                  -0.000278 + 0.000265 * t + 0.000262 * t2
                end

      (jd + c - delta_t + 0.5 + TZ / 24.0).floor
    end
    private_class_method :new_moon

    def self.sun_arc(jd)
      t = (jd - 2_451_545.5 - TZ / 24.0) / 36_525.0
      t2 = t * t
      t3 = t2 * t
      m = 357.52910 + 35_999.05030 * t - 0.0001559 * t2 - 0.00000048 * t3
      lon = 280.46645 + 36_000.76983 * t + 0.0003032 * t2 +
            (1.914600 - 0.004817 * t - 0.000014 * t2) * Math.sin(m * RAD) +
            (0.019993 - 0.000101 * t) * Math.sin(2 * m * RAD) +
            0.000290 * Math.sin(3 * m * RAD)
      ((lon % 360.0) / 30.0).floor
    end
    private_class_method :sun_arc

    def self.month11_start(year)
      k = ((Date.new(year, 12, 31).jd - 2_415_021) / 29.530588853).floor
      nm = new_moon(k)
      sun_arc(nm) >= 9 ? new_moon(k - 1) : nm
    end
    private_class_method :month11_start

    def self.leap_month_offset(a11)
      k = ((a11 - 2_415_021.076998695) / 29.530588853 + 0.5).floor
      last = nil
      i = 1
      arc = sun_arc(new_moon(k + i))
      while arc != last && i < 14
        last = arc
        i += 1
        arc = sun_arc(new_moon(k + i))
      end
      i - 1
    end
    private_class_method :leap_month_offset
  end
end
