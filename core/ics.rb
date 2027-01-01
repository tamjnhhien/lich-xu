# frozen_string_literal: true

require "date"

module LichXu
  # Sinh tệp iCalendar (RFC 5545) cho lễ phụng vụ cả ngày và sinh hoạt giáo xứ lặp lại.
  module ICS
    CRLF = "\r\n"
    MAX_LINE_BYTES = 75
    FEAST_RANKS = %w[SOLEMNITY FEAST MEMORIAL TET COMMEMORATION HOLY TRIDUUM].freeze

    def self.escape_text(text)
      text.to_s
          .gsub("\\", "\\\\\\\\")
          .gsub("\r\n", "\\n")
          .gsub("\n", "\\n")
          .gsub(",", "\\,")
          .gsub(";", "\\;")
    end

    # Gập dòng theo đúng giới hạn 75 byte của RFC 5545 và đi từng ký tự UTF-8
    # để không bao giờ cắt ngang một chữ tiếng Việt có dấu.
    def self.fold_line(line)
      return line if line.bytesize <= MAX_LINE_BYTES

      chunks = []
      current = +""
      limit = MAX_LINE_BYTES

      line.each_char do |ch|
        if current.bytesize + ch.bytesize > limit && !current.empty?
          chunks << current
          current = +" "
          limit = MAX_LINE_BYTES
        end
        current << ch
      end
      chunks << current unless current.empty?
      chunks.join(CRLF)
    end

    def self.render_lines(lines)
      "#{lines.map { |l| fold_line(l) }.join(CRLF)}#{CRLF}"
    end

    def self.feasts(year, days, parish_name: "Giáo xứ Mẫu")
      lines = [
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//Lich Xu//Lich Phung Vu//VI",
        "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH",
        "X-WR-CALNAME:#{escape_text("Lịch Phụng Vụ #{year} - #{parish_name}")}"
      ]

      dtstamp = format("%04d0101T000000Z", year)

      days.each do |day|
        next unless include_in_feasts_ics?(day)

        d = Date.iso8601(day.date)
        dtstart = d.strftime("%Y%m%d")
        dtend = (d + 1).strftime("%Y%m%d")
        uid_slug = day.key || day.rank.downcase

        desc_parts = [day.label]
        desc_parts << "Giữ chay và kiêng thịt." if day.fast
        desc_parts << "Dời từ ngày #{day.movedFrom}." if day.movedFrom

        lines << "BEGIN:VEVENT"
        lines << "UID:le-#{day.date}-#{uid_slug}@lich-xu"
        lines << "DTSTAMP:#{dtstamp}"
        lines << "DTSTART;VALUE=DATE:#{dtstart}"
        lines << "DTEND;VALUE=DATE:#{dtend}"
        lines << "SUMMARY:#{escape_text(day.title)}"
        lines << "DESCRIPTION:#{escape_text(desc_parts.join(' '))}"
        lines << "END:VEVENT"
      end

      lines << "END:VCALENDAR"
      render_lines(lines)
    end

    def self.parish(parish_obj)
      tz = parish_obj.timezone
      lines = [
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//Lich Xu//Sinh Hoat Giao Xu//VI",
        "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH",
        "X-WR-CALNAME:#{escape_text("Sinh hoạt #{parish_obj.name}")}",
        "X-WR-TIMEZONE:#{tz}",
        "BEGIN:VTIMEZONE",
        "TZID:#{tz}",
        "BEGIN:STANDARD",
        "DTSTART:19700101T000000",
        "TZOFFSETFROM:+0700",
        "TZOFFSETTO:+0700",
        "TZNAME:+07",
        "END:STANDARD",
        "END:VTIMEZONE"
      ]

      parish_obj.gatherings.each do |g|
        start_h, start_m = g[:start].split(":").map(&:to_i)
        end_total = start_h * 60 + start_m + g[:minutes]
        day_carry, rem_min = end_total.divmod(24 * 60)
        end_h, end_m = rem_min.divmod(60)

        start_date = g[:from]
        end_date = start_date + day_carry
        dtstart = format("%sT%02d%02d00", start_date.strftime("%Y%m%d"), start_h, start_m)
        dtend = format("%sT%02d%02d00", end_date.strftime("%Y%m%d"), end_h, end_m)
        dtstamp = "#{start_date.strftime('%Y%m%d')}T000000Z"

        lines << "BEGIN:VEVENT"
        lines << "UID:sinh-hoat-#{g[:id]}@lich-xu"
        lines << "DTSTAMP:#{dtstamp}"
        lines << "DTSTART;TZID=#{tz}:#{dtstart}"
        lines << "DTEND;TZID=#{tz}:#{dtend}"
        lines << "RRULE:#{g[:rrule]}" if g[:rrule]

        unless g[:except].empty?
          exdates = g[:except].sort.map do |ex_iso|
            format("%sT%02d%02d00", Date.iso8601(ex_iso).strftime("%Y%m%d"), start_h, start_m)
          end
          lines << "EXDATE;TZID=#{tz}:#{exdates.join(',')}"
        end

        lines << "SUMMARY:#{escape_text(g[:title])}"
        lines << "LOCATION:#{escape_text(g[:place])}"
        lines << "END:VEVENT"
      end

      lines << "END:VCALENDAR"
      render_lines(lines)
    end

    def self.include_in_feasts_ics?(day)
      !day.key.nil? || FEAST_RANKS.include?(day.rank) || day.title == "Chúa Nhật Lễ Lá"
    end
    private_class_method :include_in_feasts_ics?
  end
end
