/// Times keep the city's clock, so a slot reads the same on any phone.
class CityTime {
  CityTime(this.instant, this._offsetMinutes);

  final DateTime instant;
  final int _offsetMinutes;

  /// The city's date and hour, stored in a UTC value so nothing shifts it again.
  DateTime get local => instant.toUtc().add(Duration(minutes: _offsetMinutes));
}

List<String> _strings(Object? value) => (value as List? ?? const []).cast<String>();

class City {
  City({required this.id, required this.name, required this.open, required this.waiting, required this.needed});

  City.fromJson(Map<String, dynamic> json)
      : this(
          id: json['id'],
          name: json['name'],
          open: json['open'],
          waiting: json['waiting'],
          needed: json['needed'],
        );

  final String id;
  final String name;
  final bool open;
  final int waiting;
  final int needed;
}

/// A city the person can move to.
class CityChoice {
  CityChoice({required this.id, required this.name, required this.open});

  CityChoice.fromJson(Map<String, dynamic> json) : this(id: json['id'], name: json['name'], open: json['open']);

  final String id;
  final String name;
  final bool open;
}

class Me {
  Me({
    required this.id,
    required this.firstName,
    required this.languages,
    required this.interests,
    required this.womenOnly,
    required this.onBreak,
    required this.university,
    required this.city,
    this.pausedUntil,
    this.suspended = false,
    this.emailReminders = true,
  });

  Me.fromJson(Map<String, dynamic> json)
      : this(
          id: json['id'],
          firstName: json['first_name'],
          languages: _strings(json['languages']),
          interests: _strings(json['interests']),
          womenOnly: json['women_only'],
          onBreak: json['on_break'],
          university: json['university'],
          city: City.fromJson(json['city']),
          pausedUntil: json['paused_until'] == null ? null : DateTime.parse(json['paused_until']),
          suspended: json['suspended'],
          emailReminders: json['email_reminders'],
        );

  final String id;
  final String firstName;
  final List<String> languages;
  final List<String> interests;
  final bool womenOnly;
  final bool onBreak;
  final DateTime? pausedUntil;

  /// Someone from the team stopped this person's matching after a report.
  final bool suspended;
  final bool emailReminders;
  final String university;
  final City city;
}

class ProfileDraft {
  ProfileDraft({this.firstName = '', Set<String>? languages, Set<String>? interests, this.womenOnly = false})
      : languages = languages ?? {},
        interests = interests ?? {};

  ProfileDraft.from(Me me)
      : this(
          firstName: me.firstName,
          languages: me.languages.toSet(),
          interests: me.interests.toSet(),
          womenOnly: me.womenOnly,
        );

  String firstName;
  Set<String> languages;
  Set<String> interests;
  bool womenOnly;

  /// Consents given during this edit: age_18, student, terms, matching, women_only.
  Set<String> consents = {};
}

/// What became of the person's choice for a slot.
enum ChoiceStatus { open, matched, standby, unmatched }

class Slot {
  Slot({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.closesAt,
    required this.open,
    this.status,
    this.activities = const [],
  });

  factory Slot.fromJson(Map<String, dynamic> json) {
    CityTime time(String key) => CityTime(DateTime.parse(json[key]), json['offset_min']);
    return Slot(
      id: json['id'],
      startsAt: time('starts_at'),
      endsAt: time('ends_at'),
      closesAt: time('closes_at'),
      open: json['open'],
      status: json['status'] == null ? null : ChoiceStatus.values.byName(json['status']),
      activities: _strings(json['activities']),
    );
  }

  final String id;
  final CityTime startsAt;
  final CityTime endsAt;
  final CityTime closesAt;
  final bool open;
  final ChoiceStatus? status;
  final List<String> activities;
}

class Member {
  Member({required this.id, required this.firstName, required this.university});

  Member.fromJson(Map<String, dynamic> json)
      : this(id: json['id'], firstName: json['first_name'], university: json['university']);

  final String id;
  final String firstName;
  final String university;
}

class Place {
  Place({required this.name, required this.address, required this.landmarkFr, required this.landmarkEn});

  Place.fromJson(Map<String, dynamic> json)
      : this(
          name: json['name'],
          address: json['address'],
          landmarkFr: json['landmark_fr'],
          landmarkEn: json['landmark_en'],
        );

  final String name;
  final String address;
  final String landmarkFr;
  final String landmarkEn;
}

enum GroupStatus { inviting, confirmed, completed, cancelled }

enum SeatStatus { invited, standby, confirmed, cancelled, expired, attended, noShow }

class Group {
  Group({
    required this.id,
    required this.status,
    required this.mySeat,
    required this.startsAt,
    required this.endsAt,
    required this.reconfirmFrom,
    required this.reconfirmBy,
    required this.language,
    required this.areaFr,
    required this.areaEn,
    required this.members,
    this.respondBy,
    this.reconfirmed = false,
    this.contested = false,
    this.returning = false,
    this.gaveFeedback = false,
    this.place,
    this.mutual = const [],
  });

  factory Group.fromJson(Map<String, dynamic> json) {
    CityTime time(String key) => CityTime(DateTime.parse(json[key]), json['offset_min']);
    return Group(
      id: json['id'],
      status: GroupStatus.values.byName(json['status']),
      mySeat: json['my_status'] == 'no_show' ? SeatStatus.noShow : SeatStatus.values.byName(json['my_status']),
      startsAt: time('starts_at'),
      endsAt: time('ends_at'),
      respondBy: json['respond_by'] == null ? null : time('respond_by'),
      reconfirmFrom: time('reconfirm_from'),
      reconfirmBy: time('reconfirm_by'),
      reconfirmed: json['reconfirmed'],
      contested: json['contested'],
      language: json['language'],
      returning: json['returning'],
      gaveFeedback: json['gave_feedback'],
      areaFr: json['area_fr'] ?? '',
      areaEn: json['area_en'] ?? '',
      place: json['place'] == null ? null : Place.fromJson(json['place']),
      members: [for (final m in json['members']) Member.fromJson(m)],
      mutual: _strings(json['mutual']),
    );
  }

  final String id;
  final GroupStatus status;
  final SeatStatus mySeat;
  final CityTime startsAt;
  final CityTime endsAt;
  final CityTime? respondBy;
  final CityTime reconfirmFrom;
  final CityTime reconfirmBy;
  final bool reconfirmed;
  final bool contested;
  final String language;
  final bool returning;
  final bool gaveFeedback;
  final String areaFr;
  final String areaEn;

  /// Null until the person says yes.
  final Place? place;
  final List<Member> members;

  /// First names of people in this group who also wanted to see the person again.
  final List<String> mutual;

  bool get holdsSeat =>
      mySeat == SeatStatus.confirmed || mySeat == SeatStatus.attended || mySeat == SeatStatus.noShow;
}

class Message {
  Message({required this.id, required this.from, required this.body, required this.sentAt, this.hidden = false});

  Message.fromJson(Map<String, dynamic> json)
      : this(
          id: json['id'],
          from: json['profile_id'],
          body: json['body'],
          sentAt: DateTime.parse(json['created_at']),
          hidden: json['hidden_at'] != null,
        );

  final String id;
  final String from;
  final String body;
  final DateTime sentAt;
  final bool hidden;
}

class FeedbackDraft {
  final Set<String> came = {};
  final Set<String> seeAgain = {};
  bool again = true;
  String note = '';
}

class Person {
  Person({required this.id, required this.firstName});

  Person.fromJson(Map<String, dynamic> json) : this(id: json['id'], firstName: json['first_name']);

  final String id;
  final String firstName;
}

enum ReportStatus { received, reading, closed }

class Report {
  Report({required this.id, required this.reason, required this.status, this.reply = ''});

  Report.fromJson(Map<String, dynamic> json)
      : this(
          id: json['id'],
          reason: json['reason'],
          status: ReportStatus.values.byName(json['status']),
          reply: json['reply'],
        );

  final String id;
  final String reason;
  final ReportStatus status;
  final String reply;
}
