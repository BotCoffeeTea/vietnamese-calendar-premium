import '../../calendar/domain/lunar_date.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import 'event_models.dart';

class EventOccurrence {
  const EventOccurrence({required this.event, required this.date});

  final AppEvent event;
  final SolarDate date;

  LunarDate get lunarDate => VietnamCalendarEngine.solarToLunar(date);
}
