# CI chỉ gọi bốn lệnh này. Bên trong dùng Ruby 3.4 thuần thư viện chuẩn.
.PHONY: setup check build clean

TODAY ?= $(shell TZ=Asia/Ho_Chi_Minh date +%F)

setup:   ## kiểm tra Ruby đã sẵn sàng
	ruby -v

check:   ## chạy kiểm thử Minitest
	ruby -Itest -Icore -e 'Dir.glob("test/*_test.rb").sort.each { |f| require File.expand_path(f) }'

build: clean  ## xuất trang tĩnh vào dist/
	ruby bin/lich --today "$(TODAY)" --out dist

clean:
	rm -rf dist
