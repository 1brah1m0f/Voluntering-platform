/// A table of the database that the app keeps a copy of.
enum Section {
  opportunities('opportunities', 'id', '*', order: 'deadline', needsAccount: false),
  saved('saved_opportunities', 'opportunity_id', 'opportunity_id, status, created_at, updated_at, share_contact, checklist, note'),
  profile(
    'profiles',
    'id',
    'id, email, full_name, interests, country, account_type, is_admin, digest_opt_out, reminders_opt_out, about, avatar_url, headline, roadmap, student_prefs, prefs',
  ),
  notes('notes', 'id', 'id, body, color, pinned, created_at, updated_at', order: 'updated_at'),
  searches('saved_searches', 'id', 'id, name, params, last_seen_at, created_at', order: 'created_at'),
  letters('letters', 'opportunity_id', 'opportunity_id, content, updated_at'),
  scholarships('scholarships', 'id', '*', order: 'sort', studentOnly: true),
  universities('universities', 'id', '*', order: 'sort', studentOnly: true),
  shortlist('student_shortlist', 'university_id', 'university_id, status', studentOnly: true),
  savedScholarships('student_saved_scholarships', 'scholarship_id', 'scholarship_id, status', studentOnly: true);

  const Section(this.table, this.key, this.columns, {this.order, this.needsAccount = true, this.studentOnly = false});

  final String table;

  /// The column that tells the person's rows apart.
  final String key;
  final String columns;
  final String? order;
  final bool needsAccount;

  /// Readable only by student accounts and admins.
  final bool studentOnly;

  /// What a person without an account can keep on the phone; signing in moves it to the account.
  bool get forGuests => this == saved || this == notes || this == letters;
}

/// One change to one row. Written down, so it can wait for the internet.
class Change {
  const Change.insert(this.section, this.id, [this.values = const {}]) : action = 'insert';
  const Change.update(this.section, this.id, this.values) : action = 'update';

  /// Updates the row, or adds it when there is none.
  const Change.put(this.section, this.id, this.values) : action = 'put';
  const Change.delete(this.section, this.id) : action = 'delete', values = const {};
  const Change._(this.section, this.action, this.id, this.values);

  final Section section;
  final String action;
  final String id;
  final Map<String, dynamic> values;

  Map<String, dynamic> toJson() => {'section': section.name, 'action': action, 'id': id, 'values': values};

  static Change fromJson(Map<String, dynamic> j) =>
      Change._(Section.values.byName(j['section'] as String), j['action'] as String, j['id'] as String, (j['values'] as Map).cast());

  /// The section's rows after this change.
  List<Map<String, dynamic>> applyTo(List<Map<String, dynamic>> rows, DateTime now) {
    final at = rows.indexWhere((r) => r[section.key] == id);
    final stamp = section.columns.contains('updated_at') ? {'updated_at': now.toUtc().toIso8601String()} : const <String, dynamic>{};
    return switch (action) {
      'delete' => [
        for (final r in rows)
          if (r[section.key] != id) r,
      ],
      _ when at >= 0 => [...rows]..[at] = {...rows[at], ...values, ...stamp},
      'update' => rows,
      _ => [
        ...rows,
        {section.key: id, if (section.columns.contains('created_at')) 'created_at': now.toUtc().toIso8601String(), ...stamp, ...values},
      ],
    };
  }
}
