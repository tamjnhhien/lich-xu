# frozen_string_literal: true

require "date"
require "yaml"
require_relative "models"

module LichXu
  class UnsupportedRruleError < ArgumentError; end

  class Parish
    DEFAULT_PARISH_PATH = File.expand_path("../data/sinh-hoat.yml", __dir__)
    DAY_CODES = %w[SU MO TU WE TH FR SA].freeze

    attr_reader :name, :timezone, :gatherings, :signups

    def initialize(data = nil)
      raw = data || YAML.safe_load_file(DEFAULT_PARISH_PATH)
      @name = raw.fetch("parish")
      @timezone = raw.fetch("timezone", "Asia/Ho_Chi_Minh")
      @signups = raw.fetch("signups", {})
      @gatherings = raw.fetch("gatherings", []).map { |g| parse_gathering(g) }
    end

    def agenda(date)
      d = to_date(date)
      iso = d.iso8601
      day_signups = @signups[iso] || {}

      @gatherings
        .select { |g| occurs_on?(g, d, iso) }
        .map { |g| build_gathering(g, day_signups[g[:id]] || {}) }
        .sort_by(&:start)
    end

    # Luật 3: Ca trực thiếu người phải hiện rõ từ hôm đó tới hết ba ngày sau (0..3).
    def shortages(date)
      base = to_date(date)
      (0..3).flat_map do |offset|
        target = base + offset
        target_iso = target.iso8601
        agenda(target).flat_map do |gathering|
          gathering.roles
            .select { |r| r.have < r.need }
            .map do |r|
              Shortage.new(
                date: target_iso,
                daysLeft: offset,
                id: gathering.id,
                title: gathering.title,
                start: gathering.start,
                role: r.role,
                missing: r.need - r.have
              )
            end
        end
      end
    end

    # Trả về các sinh hoạt chỉ diễn ra một lần trong ngày (không có rrule), dùng cho tờ tháng.
    def one_off_agenda(date)
      d = to_date(date)
      iso = d.iso8601
      @gatherings
        .select { |g| g[:rrule].nil? && occurs_on?(g, d, iso) }
        .map { |g| build_gathering(g, {}) }
        .sort_by(&:start)
    end

    private

    def to_date(value)
      value.is_a?(Date) ? value : Date.iso8601(value.to_s)
    end

    def parse_gathering(g)
      rrule_str = g["rrule"]
      parsed_rule = rrule_str ? parse_rrule!(rrule_str) : nil
      {
        id: g.fetch("id"),
        title: g.fetch("title"),
        start: g.fetch("start"),
        minutes: Integer(g.fetch("minutes")),
        place: g.fetch("place"),
        from: Date.iso8601(g.fetch("from")),
        rrule: rrule_str,
        parsed_rule: parsed_rule,
        except: Array(g["except"]).map(&:to_s),
        roles: g["roles"] || {}
      }
    end

    # Chỉ chấp nhận đúng 3 dạng RRULE trong hợp đồng; gặp luật lạ phải báo lỗi ngay lúc build.
    def parse_rrule!(rrule_str)
      parts = rrule_str.split(";").each_with_object({}) do |pair, h|
        key, val = pair.split("=", 2)
        raise UnsupportedRruleError, "RRULE không đúng cú pháp: #{rrule_str.inspect}" if key.nil? || val.nil? || val.empty? || h.key?(key)

        h[key] = val
      end

      freq = parts["FREQ"]
      case freq
      when "DAILY"
        raise UnsupportedRruleError, "RRULE DAILY không hỗ trợ thêm tham số: #{rrule_str.inspect}" unless parts.keys == ["FREQ"]

        { freq: :daily }
      when "WEEKLY"
        raise UnsupportedRruleError, "RRULE WEEKLY chỉ hỗ trợ BYDAY: #{rrule_str.inspect}" unless parts.keys.sort == %w[BYDAY FREQ]

        days = parts["BYDAY"].split(",")
        if days.empty? || !days.all? { |code| DAY_CODES.include?(code) }
          raise UnsupportedRruleError, "BYDAY không hợp lệ trong #{rrule_str.inspect}"
        end

        { freq: :weekly, byday: days }
      when "MONTHLY"
        raise UnsupportedRruleError, "RRULE MONTHLY chỉ hỗ trợ BYDAY=nXX: #{rrule_str.inspect}" unless parts.keys.sort == %w[BYDAY FREQ]

        match = /\A([1-5])(SU|MO|TU|WE|TH|FR|SA)\z/.match(parts["BYDAY"])
        raise UnsupportedRruleError, "BYDAY tháng không hợp lệ trong #{rrule_str.inspect}" unless match

        { freq: :monthly, nth: match[1].to_i, day_code: match[2] }
      else
        raise UnsupportedRruleError, "Không hỗ trợ RRULE #{rrule_str.inspect}"
      end
    end

    def occurs_on?(g, date, iso)
      return false if date < g[:from] || g[:except].include?(iso)
      return date == g[:from] if g[:parsed_rule].nil?

      rule = g[:parsed_rule]
      code = DAY_CODES[date.wday]
      case rule[:freq]
      when :daily
        true
      when :weekly
        rule[:byday].include?(code)
      when :monthly
        code == rule[:day_code] && ((date.day - 1) / 7 + 1) == rule[:nth]
      end
    end

    def build_gathering(g, signup_for_gathering)
      roles = g[:roles].map do |role_name, need|
        signed = signup_for_gathering[role_name]
        volunteers = signed.is_a?(Array) ? signed.map { |person| Volunteer.new(name: person, role: role_name) } : []
        have = signed.is_a?(Array) ? volunteers.length : (signed || 0)
        Role.new(role: role_name, need: need, have: have, people: volunteers.map(&:name))
      end

      h, m = g[:start].split(":").map(&:to_i)
      end_total = h * 60 + m + g[:minutes]
      end_time = format("%02d:%02d", (end_total / 60) % 24, end_total % 60)

      Gathering.new(
        id: g[:id],
        title: g[:title],
        start: g[:start],
        end: end_time,
        place: g[:place],
        roles: roles
      )
    end
  end
end
