module LedgerEngine
  class Account
    module Refilled
      PERIOD_LENGTHS = %w[day week month].freeze

      Period = Data.define(:starts_on, :ends_on, :moved_out, :to_remainder)

      def refilled? = allowance.present?

      def refill_and_close!(today: today_in_zone)
        period_starts_through(today).each do |start|
          fill(start)
          close(start) if period_end(start) < today
        end
      end

      def unclosed_period_starts(today: today_in_zone)
        filled = entries_in.standing.where(period_part: "fill").pluck(:period_starts_on).to_set
        moved = entries_in.group(:on).sum(:amount).merge(entries_out.group(:on).sum(:amount).transform_values(&:-@)) { |_, coming_in, going_out| coming_in + going_out }
        ended = period_starts_through(today).select { |start| period_end(start) < today }
        ended.reject { |start| filled.include?(start) && moved.sum { |on, amount| (on <= period_end(start)) ? amount : 0 }.zero? }
      end

      def period_on(date)
        start = period_start_for(date)
        within = start..period_end(start)
        moved_out = entries_out.where(on: within, period_part: nil).sum(:amount) - entries_in.where(on: within, period_part: nil).sum(:amount)
        to_remainder = entries_out.standing.where(period_part: "close", period_starts_on: start).sum(:amount) - entries_in.standing.where(period_part: "close", period_starts_on: start).sum(:amount)
        Period.new(starts_on: start, ends_on: within.end, moved_out: moved_out, to_remainder: to_remainder)
      end

      def reclose(date)
        start = period_start_for(date)
        return unless period_end(start) < today_in_zone && filled?(start)

        Entry.standing.where(period_part: "close", period_starts_on: start).where(from_account: self).or(Entry.standing.where(period_part: "close", period_starts_on: start, to_account: self)).first&.reverse!
        close(start)
      end

      private

      def today_in_zone = Time.current.in_time_zone(time_zone).to_date

      def period_starts_through(today)
        starts = [ first_period_start ]
        starts << next_period_start(starts.last) while next_period_start(starts.last) <= today
        starts.select { |start| start <= today }
      end

      def first_period_start = period_start_for(periods_start_on)

      def period_start_for(date)
        case period_length
        when "week" then date.beginning_of_week
        when "month" then date.beginning_of_month
        else date
        end
      end

      def next_period_start(start) = start + 1.public_send(period_length)

      def period_end(start) = next_period_start(start) - 1

      def filled?(start) = entries_in.standing.exists?(period_part: "fill", period_starts_on: start)

      def fill(start)
        return if filled?(start)

        Entry.create!(book: book, from_account: refilled_from, to_account: self, amount: allowance, on: start, name: "Allowance", period_part: "fill", period_starts_on: start)
      end

      def close(start)
        left = balance_on(period_end(start))
        return if left.zero?

        from, to = left.positive? ? [ self, remainder_account ] : [ remainder_account, self ]
        Entry.create!(book: book, from_account: from, to_account: to, amount: left.abs, on: period_end(start), name: "Left at the end of the period", period_part: "close", period_starts_on: start)
      end
    end
  end
end
