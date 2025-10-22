# frozen_string_literal: true
require "roo"

module Imports
  class PeriodDetector
    # ファイル内の先頭 ~20行 x ~10列をスキャンして "2025年9月", "2025/09", "2025-09" 等を検出
    # 戻り値: "YYYY-MM" 文字列 or nil
    def self.detect(path)
      x  = Roo::Spreadsheet.open(path, extension: :xlsx)
      sh = x.sheet(0)

      wr = [sh.last_row, 20].min
      wc = [sh.last_column, 10].min

      (1..wr).each do |r|
        (1..wc).each do |c|
          v = sh.cell(r, c).to_s
          # 例: "2025年9月度給与", "2025年9月", "2025/09", "2025-09", "2025.09"
          if v =~ /(\d{4})\s*[年\/\-.]\s*(\d{1,2})\s*月?/
            y = Regexp.last_match(1).to_i
            m = Regexp.last_match(2).to_i
            return format("%04d-%02d", y, m) if (2000..2100).include?(y) && (1..12).include?(m)
          end
        end
      end
      nil
    end
  end
end
