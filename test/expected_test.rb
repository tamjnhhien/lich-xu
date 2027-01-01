# frozen_string_literal: true

require_relative "test_helper"

class ExpectedJsonTest < Minitest::Test
  def test_easter_50_years_matches_expected
    expected = TestHelper.expected.fetch("easter")
    expected.each do |year_str, iso_date|
      actual = LichXu.easter(year_str.to_i).iso8601
      assert_equal iso_date, actual, "Sai ngày Phục Sinh năm #{year_str}"
    end
  end

  def test_lunar_new_year_50_years_matches_expected
    expected = TestHelper.expected.fetch("lunarNewYear")
    expected.each do |year_str, iso_date|
      year = year_str.to_i
      found = (Date.new(year, 1, 15)..Date.new(year, 3, 5)).find do |d|
        l = LichXu.lunar(d)
        l.month == 1 && !l.leap && l.day == 1
      end
      assert_equal iso_date, found&.iso8601, "Sai ngày Mồng Một Tết năm #{year}"
    end
  end

  def test_days_match_expected_every_field
    expected_days = TestHelper.expected.fetch("days")
    by_year = expected_days.group_by { |d| d.fetch("date")[0, 4].to_i }

    by_year.each do |year, exp_list|
      actual_list = LichXu::Calendar.new(year).days.map { |d| TestHelper.plain(d) }
      assert_equal exp_list.length, actual_list.length, "Sai số ngày trong năm #{year}"

      exp_list.zip(actual_list).each do |exp, act|
        assert_equal exp, act, "Lệch ngày #{exp['date']}"
      end
    end
  end

  def test_moves_2022_to_2076_match_expected
    expected_moves = TestHelper.expected.fetch("moves")
    expected_moves.each do |entry|
      year = entry.fetch("year")
      actual_moves = LichXu::Calendar.new(year).days
        .select(&:movedFrom)
        .map { |d| { "key" => d.key || "le_tro", "home" => d.movedFrom, "date" => d.date } }

      assert_equal entry.fetch("moves"), actual_moves, "Lệch danh sách lễ bị dời năm #{year}"
    end
  end

  def test_parish_agenda_and_shortages_match_expected
    parish = LichXu::Parish.new(TestHelper.parish_data)
    TestHelper.expected.fetch("parish").each do |entry|
      d = Date.iso8601(entry.fetch("date"))
      actual_agenda = TestHelper.plain(parish.agenda(d))
      actual_shortages = TestHelper.plain(parish.shortages(d))

      assert_equal entry.fetch("agenda"), actual_agenda, "Lệch lịch sinh hoạt ngày #{entry['date']}"
      assert_equal entry.fetch("shortages"), actual_shortages, "Lệch danh sách thiếu người ngày #{entry['date']}"
    end
  end
end
