# frozen_string_literal: true

require "minitest/autorun"
require "date"
require "json"
require "yaml"
require "tmpdir"
require "fileutils"
require_relative "../core/lich_xu"

module TestHelper
  ROOT = File.expand_path("..", __dir__)
  EXPECTED_PATH = File.join(ROOT, "docs", "design", "expected.json")
  FIXED_PATH = File.join(ROOT, "data", "le-co-dinh.yml")
  PARISH_PATH = File.join(ROOT, "data", "sinh-hoat.yml")

  def self.expected
    @expected ||= JSON.parse(File.read(EXPECTED_PATH, encoding: "UTF-8"))
  end

  def self.parish_data
    YAML.safe_load_file(PARISH_PATH)
  end

  def self.fixed_data
    YAML.safe_load_file(FIXED_PATH)
  end

  # Chuyển đệ quy Data/Struct/Array/Hash sang Hash khóa chuỗi để so từng trường với expected.json.
  def self.plain(obj)
    case obj
    when Data, Struct
      obj.to_h.each_with_object({}) { |(k, v), h| h[k.to_s] = plain(v) }
    when Hash
      obj.each_with_object({}) { |(k, v), h| h[k.to_s] = plain(v) }
    when Array
      obj.map { |v| plain(v) }
    else
      obj
    end
  end
end
