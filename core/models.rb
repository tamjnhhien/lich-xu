# frozen_string_literal: true

module LichXu
  # Các kiểu dữ liệu bất biến (Data.define có sẵn từ Ruby 3.2) khớp contract/core.d.ts
  # và bốn mô hình chính trong brief: Feast, LiturgicalSeason, Gathering, Volunteer.
  Lunar = Data.define(:day, :month, :leap, :year)
  Feast = Data.define(:key, :name, :rank)
  ImpededFeast = Data.define(:key, :name, :rank, :movedTo)
  LiturgicalSeason = Data.define(:key, :name, :default_color)
  Volunteer = Data.define(:name, :role)
  Role = Data.define(:role, :need, :have, :people)
  Gathering = Data.define(:id, :title, :start, :end, :place, :roles)
  Shortage = Data.define(:date, :daysLeft, :id, :title, :start, :role, :missing)

  Day = Data.define(
    :date, :lunar, :season, :week, :label, :title, :key, :rank, :color,
    :sundayCycle, :weekdayCycle, :fast, :movedFrom, :alsoOptional, :impeded
  )

  SEASONS = {
    "ADVENT" => LiturgicalSeason.new(key: "ADVENT", name: "Mùa Vọng", default_color: "PURPLE"),
    "CHRISTMAS" => LiturgicalSeason.new(key: "CHRISTMAS", name: "Mùa Giáng Sinh", default_color: "WHITE"),
    "ORDINARY" => LiturgicalSeason.new(key: "ORDINARY", name: "Mùa Thường Niên", default_color: "GREEN"),
    "LENT" => LiturgicalSeason.new(key: "LENT", name: "Mùa Chay", default_color: "PURPLE"),
    "EASTER" => LiturgicalSeason.new(key: "EASTER", name: "Mùa Phục Sinh", default_color: "WHITE")
  }.freeze
end
