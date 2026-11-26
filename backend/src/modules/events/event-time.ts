/**
 * SQL for an event's start instant, used wherever "upcoming" vs "past" is
 * decided (events list filter, admin dashboard counts) so they always agree.
 *
 * event_date is normalized to its UTC calendar date, combined with event_time
 * (end-of-day when unset, so an event dated "today" without a time counts as
 * upcoming for the whole day), then interpreted in the event's own timezone.
 */
export function eventStartInstantSql(alias = 'e'): string {
  const p = alias ? `${alias}.` : '';
  return `((${p}event_date AT TIME ZONE 'UTC')::date + COALESCE(NULLIF(${p}event_time, '')::time, TIME '23:59:59')) ` +
    `AT TIME ZONE COALESCE(NULLIF(${p}timezone, ''), 'UTC')`;
}
