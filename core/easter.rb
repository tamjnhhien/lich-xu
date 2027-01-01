# frozen_string_literal: true

require "date"

module LichXu
  # Thuật toán Gregory vô danh (Meeus/Jones/Butcher) tính Chúa Nhật Phục Sinh
  # mà không cần bảng tra cứu, đúng cho mọi năm lịch Gregory.
  module Easter
    def self.compute(year)
      a = year % 19
      b, c = year.divmod(100)
      d, e = b.divmod(4)
      f = (b + 8) / 25
      g = (b - f + 1) / 3
      h = (19 * a + b - d - g + 15) % 30
      i, k = c.divmod(4)
      l = (32 + 2 * e + 2 * i - h - k) % 7
      m = (a + 11 * h + 22 * l) / 451
      month, p = (h + l - 7 * m + 114).divmod(31)
      Date.new(year, month, p + 1)
    end
  end
end
