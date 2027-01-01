# frozen_string_literal: true

require_relative "models"
require_relative "easter"
require_relative "lunar"
require_relative "calendar"
require_relative "parish"
require_relative "ics"
require_relative "site"

module LichXu
  def self.easter(year)
    Easter.compute(Integer(year))
  end

  def self.lunar(date)
    d = date.is_a?(Date) ? date : Date.iso8601(date.to_s)
    LunarCalendar.from_date(d)
  end
end
