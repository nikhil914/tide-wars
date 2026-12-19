class_name TideDaily
extends RefCounted
## Reasons to come back: one daily beach picked from the date, and Rising Tide, a run of
## beaches already won where the sea comes in higher every few waves. Both open once a
## beach past the teaching ones has been won.

## Shells for the first daily win of a day, plus a bonus per day of the streak.
const DAILY_PAY: int = 60
const STREAK_PAY: int = 10
const STREAK_CAP: int = 5
## Rising Tide: the tide runs one step higher every this many waves, up to RISE_CAP.
const RISE_EVERY: int = 3
const RISE_CAP: int = 2


## Days since 1 January 1970 for a date dictionary with year, month and day.
static func day_number(date: Dictionary) -> int:
	var d: Dictionary = {"year": int(date["year"]), "month": int(date["month"]), "day": int(date["day"]), "hour": 12, "minute": 0, "second": 0}
	return int(Time.get_unix_time_from_datetime_dict(d) / 86400)


static func today() -> int:
	return day_number(Time.get_date_dict_from_system())


## True once the player has won any beach where crews are picked. won is Callable(level) -> bool.
static func is_open(won: Callable) -> bool:
	for i: int in range(TideLevels.count(), TideCampaign.count()):
		if won.call(i):
			return true
	return false


## The day's beach: any open beach past the teaching ones, the same all day.
static func daily_level(day: int, newest_open: int) -> int:
	var first: int = TideLevels.count()
	var top: int = clampi(newest_open, first, TideCampaign.count() - 1)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("tide-daily-%d" % day)
	return rng.randi_range(first, top)


## Streak after a daily win today, given the last day won and the streak then.
static func streak_after(last_day: int, streak: int, day: int) -> int:
	if last_day == day:
		return maxi(streak, 1)
	if last_day == day - 1:
		return streak + 1
	return 1


static func daily_pay(streak: int) -> int:
	return DAILY_PAY + STREAK_PAY * (clampi(streak, 1, STREAK_CAP) - 1)


## Beach for a Rising Tide wave (0 first), from the won beaches past the teaching ones.
static func rising_level(run_seed: int, wave: int, won: Callable) -> int:
	var pool: Array[int] = []
	for i: int in range(TideLevels.count(), TideCampaign.count()):
		if won.call(i):
			pool.append(i)
	if pool.is_empty():
		return TideLevels.count()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("tide-rising-%d-%d" % [run_seed, wave])
	return pool[rng.randi_range(0, pool.size() - 1)]


## Extra tide height for a wave.
static func rising_offset(wave: int) -> int:
	return mini(floori(float(wave) / RISE_EVERY), RISE_CAP)


## Raises a beach's tide schedule by offset, never past high sand's step below the top.
static func raise_schedule(board: TideBoard, offset: int) -> void:
	if offset <= 0:
		return
	var out: Array[int] = []
	for t: int in board.schedule:
		out.append(maxi(t, mini(t + offset, 2)))
	board.schedule = out
