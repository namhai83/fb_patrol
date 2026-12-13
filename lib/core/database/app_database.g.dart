// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $TechnicianSessionsTable extends TechnicianSessions
    with TableInfo<$TechnicianSessionsTable, TechnicianSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TechnicianSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _technicianIdMeta = const VerificationMeta(
    'technicianId',
  );
  @override
  late final GeneratedColumn<String> technicianId = GeneratedColumn<String>(
    'technician_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _technicianEmailMeta = const VerificationMeta(
    'technicianEmail',
  );
  @override
  late final GeneratedColumn<String> technicianEmail = GeneratedColumn<String>(
    'technician_email',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _technicianNameMeta = const VerificationMeta(
    'technicianName',
  );
  @override
  late final GeneratedColumn<String> technicianName = GeneratedColumn<String>(
    'technician_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authProviderMeta = const VerificationMeta(
    'authProvider',
  );
  @override
  late final GeneratedColumn<String> authProvider = GeneratedColumn<String>(
    'auth_provider',
    aliasedName,
    false,
    check: () => authProvider.isIn(const <String>['supabase', 'direct']),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('supabase'),
  );
  static const VerificationMeta _tokenExpiresAtMeta = const VerificationMeta(
    'tokenExpiresAt',
  );
  @override
  late final GeneratedColumn<String> tokenExpiresAt = GeneratedColumn<String>(
    'token_expires_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastOnlineAuthAtMeta = const VerificationMeta(
    'lastOnlineAuthAt',
  );
  @override
  late final GeneratedColumn<String> lastOnlineAuthAt = GeneratedColumn<String>(
    'last_online_auth_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isActiveMeta = const VerificationMeta(
    'isActive',
  );
  @override
  late final GeneratedColumn<int> isActive = GeneratedColumn<int>(
    'is_active',
    aliasedName,
    false,
    check: () => isActive.isIn(const <int>[0, 1]),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    technicianId,
    technicianEmail,
    technicianName,
    authProvider,
    tokenExpiresAt,
    lastOnlineAuthAt,
    isActive,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'technician_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<TechnicianSessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('technician_id')) {
      context.handle(
        _technicianIdMeta,
        technicianId.isAcceptableOrUnknown(
          data['technician_id']!,
          _technicianIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianIdMeta);
    }
    if (data.containsKey('technician_email')) {
      context.handle(
        _technicianEmailMeta,
        technicianEmail.isAcceptableOrUnknown(
          data['technician_email']!,
          _technicianEmailMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianEmailMeta);
    }
    if (data.containsKey('technician_name')) {
      context.handle(
        _technicianNameMeta,
        technicianName.isAcceptableOrUnknown(
          data['technician_name']!,
          _technicianNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianNameMeta);
    }
    if (data.containsKey('auth_provider')) {
      context.handle(
        _authProviderMeta,
        authProvider.isAcceptableOrUnknown(
          data['auth_provider']!,
          _authProviderMeta,
        ),
      );
    }
    if (data.containsKey('token_expires_at')) {
      context.handle(
        _tokenExpiresAtMeta,
        tokenExpiresAt.isAcceptableOrUnknown(
          data['token_expires_at']!,
          _tokenExpiresAtMeta,
        ),
      );
    }
    if (data.containsKey('last_online_auth_at')) {
      context.handle(
        _lastOnlineAuthAtMeta,
        lastOnlineAuthAt.isAcceptableOrUnknown(
          data['last_online_auth_at']!,
          _lastOnlineAuthAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastOnlineAuthAtMeta);
    }
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {technicianId};
  @override
  TechnicianSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TechnicianSessionRow(
      technicianId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_id'],
      )!,
      technicianEmail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_email'],
      )!,
      technicianName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_name'],
      )!,
      authProvider: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}auth_provider'],
      )!,
      tokenExpiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}token_expires_at'],
      ),
      lastOnlineAuthAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_online_auth_at'],
      )!,
      isActive: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_active'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $TechnicianSessionsTable createAlias(String alias) {
    return $TechnicianSessionsTable(attachedDatabase, alias);
  }
}

class TechnicianSessionRow extends DataClass
    implements Insertable<TechnicianSessionRow> {
  final String technicianId;
  final String technicianEmail;
  final String technicianName;
  final String authProvider;
  final String? tokenExpiresAt;
  final String lastOnlineAuthAt;
  final int isActive;
  final String createdAt;
  final String updatedAt;
  const TechnicianSessionRow({
    required this.technicianId,
    required this.technicianEmail,
    required this.technicianName,
    required this.authProvider,
    this.tokenExpiresAt,
    required this.lastOnlineAuthAt,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['technician_id'] = Variable<String>(technicianId);
    map['technician_email'] = Variable<String>(technicianEmail);
    map['technician_name'] = Variable<String>(technicianName);
    map['auth_provider'] = Variable<String>(authProvider);
    if (!nullToAbsent || tokenExpiresAt != null) {
      map['token_expires_at'] = Variable<String>(tokenExpiresAt);
    }
    map['last_online_auth_at'] = Variable<String>(lastOnlineAuthAt);
    map['is_active'] = Variable<int>(isActive);
    map['created_at'] = Variable<String>(createdAt);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  TechnicianSessionsCompanion toCompanion(bool nullToAbsent) {
    return TechnicianSessionsCompanion(
      technicianId: Value(technicianId),
      technicianEmail: Value(technicianEmail),
      technicianName: Value(technicianName),
      authProvider: Value(authProvider),
      tokenExpiresAt: tokenExpiresAt == null && nullToAbsent
          ? const Value.absent()
          : Value(tokenExpiresAt),
      lastOnlineAuthAt: Value(lastOnlineAuthAt),
      isActive: Value(isActive),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory TechnicianSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TechnicianSessionRow(
      technicianId: serializer.fromJson<String>(json['technicianId']),
      technicianEmail: serializer.fromJson<String>(json['technicianEmail']),
      technicianName: serializer.fromJson<String>(json['technicianName']),
      authProvider: serializer.fromJson<String>(json['authProvider']),
      tokenExpiresAt: serializer.fromJson<String?>(json['tokenExpiresAt']),
      lastOnlineAuthAt: serializer.fromJson<String>(json['lastOnlineAuthAt']),
      isActive: serializer.fromJson<int>(json['isActive']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'technicianId': serializer.toJson<String>(technicianId),
      'technicianEmail': serializer.toJson<String>(technicianEmail),
      'technicianName': serializer.toJson<String>(technicianName),
      'authProvider': serializer.toJson<String>(authProvider),
      'tokenExpiresAt': serializer.toJson<String?>(tokenExpiresAt),
      'lastOnlineAuthAt': serializer.toJson<String>(lastOnlineAuthAt),
      'isActive': serializer.toJson<int>(isActive),
      'createdAt': serializer.toJson<String>(createdAt),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  TechnicianSessionRow copyWith({
    String? technicianId,
    String? technicianEmail,
    String? technicianName,
    String? authProvider,
    Value<String?> tokenExpiresAt = const Value.absent(),
    String? lastOnlineAuthAt,
    int? isActive,
    String? createdAt,
    String? updatedAt,
  }) => TechnicianSessionRow(
    technicianId: technicianId ?? this.technicianId,
    technicianEmail: technicianEmail ?? this.technicianEmail,
    technicianName: technicianName ?? this.technicianName,
    authProvider: authProvider ?? this.authProvider,
    tokenExpiresAt: tokenExpiresAt.present
        ? tokenExpiresAt.value
        : this.tokenExpiresAt,
    lastOnlineAuthAt: lastOnlineAuthAt ?? this.lastOnlineAuthAt,
    isActive: isActive ?? this.isActive,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  TechnicianSessionRow copyWithCompanion(TechnicianSessionsCompanion data) {
    return TechnicianSessionRow(
      technicianId: data.technicianId.present
          ? data.technicianId.value
          : this.technicianId,
      technicianEmail: data.technicianEmail.present
          ? data.technicianEmail.value
          : this.technicianEmail,
      technicianName: data.technicianName.present
          ? data.technicianName.value
          : this.technicianName,
      authProvider: data.authProvider.present
          ? data.authProvider.value
          : this.authProvider,
      tokenExpiresAt: data.tokenExpiresAt.present
          ? data.tokenExpiresAt.value
          : this.tokenExpiresAt,
      lastOnlineAuthAt: data.lastOnlineAuthAt.present
          ? data.lastOnlineAuthAt.value
          : this.lastOnlineAuthAt,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TechnicianSessionRow(')
          ..write('technicianId: $technicianId, ')
          ..write('technicianEmail: $technicianEmail, ')
          ..write('technicianName: $technicianName, ')
          ..write('authProvider: $authProvider, ')
          ..write('tokenExpiresAt: $tokenExpiresAt, ')
          ..write('lastOnlineAuthAt: $lastOnlineAuthAt, ')
          ..write('isActive: $isActive, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    technicianId,
    technicianEmail,
    technicianName,
    authProvider,
    tokenExpiresAt,
    lastOnlineAuthAt,
    isActive,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TechnicianSessionRow &&
          other.technicianId == this.technicianId &&
          other.technicianEmail == this.technicianEmail &&
          other.technicianName == this.technicianName &&
          other.authProvider == this.authProvider &&
          other.tokenExpiresAt == this.tokenExpiresAt &&
          other.lastOnlineAuthAt == this.lastOnlineAuthAt &&
          other.isActive == this.isActive &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class TechnicianSessionsCompanion
    extends UpdateCompanion<TechnicianSessionRow> {
  final Value<String> technicianId;
  final Value<String> technicianEmail;
  final Value<String> technicianName;
  final Value<String> authProvider;
  final Value<String?> tokenExpiresAt;
  final Value<String> lastOnlineAuthAt;
  final Value<int> isActive;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const TechnicianSessionsCompanion({
    this.technicianId = const Value.absent(),
    this.technicianEmail = const Value.absent(),
    this.technicianName = const Value.absent(),
    this.authProvider = const Value.absent(),
    this.tokenExpiresAt = const Value.absent(),
    this.lastOnlineAuthAt = const Value.absent(),
    this.isActive = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TechnicianSessionsCompanion.insert({
    required String technicianId,
    required String technicianEmail,
    required String technicianName,
    this.authProvider = const Value.absent(),
    this.tokenExpiresAt = const Value.absent(),
    required String lastOnlineAuthAt,
    this.isActive = const Value.absent(),
    required String createdAt,
    required String updatedAt,
    this.rowid = const Value.absent(),
  }) : technicianId = Value(technicianId),
       technicianEmail = Value(technicianEmail),
       technicianName = Value(technicianName),
       lastOnlineAuthAt = Value(lastOnlineAuthAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<TechnicianSessionRow> custom({
    Expression<String>? technicianId,
    Expression<String>? technicianEmail,
    Expression<String>? technicianName,
    Expression<String>? authProvider,
    Expression<String>? tokenExpiresAt,
    Expression<String>? lastOnlineAuthAt,
    Expression<int>? isActive,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (technicianId != null) 'technician_id': technicianId,
      if (technicianEmail != null) 'technician_email': technicianEmail,
      if (technicianName != null) 'technician_name': technicianName,
      if (authProvider != null) 'auth_provider': authProvider,
      if (tokenExpiresAt != null) 'token_expires_at': tokenExpiresAt,
      if (lastOnlineAuthAt != null) 'last_online_auth_at': lastOnlineAuthAt,
      if (isActive != null) 'is_active': isActive,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TechnicianSessionsCompanion copyWith({
    Value<String>? technicianId,
    Value<String>? technicianEmail,
    Value<String>? technicianName,
    Value<String>? authProvider,
    Value<String?>? tokenExpiresAt,
    Value<String>? lastOnlineAuthAt,
    Value<int>? isActive,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return TechnicianSessionsCompanion(
      technicianId: technicianId ?? this.technicianId,
      technicianEmail: technicianEmail ?? this.technicianEmail,
      technicianName: technicianName ?? this.technicianName,
      authProvider: authProvider ?? this.authProvider,
      tokenExpiresAt: tokenExpiresAt ?? this.tokenExpiresAt,
      lastOnlineAuthAt: lastOnlineAuthAt ?? this.lastOnlineAuthAt,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (technicianId.present) {
      map['technician_id'] = Variable<String>(technicianId.value);
    }
    if (technicianEmail.present) {
      map['technician_email'] = Variable<String>(technicianEmail.value);
    }
    if (technicianName.present) {
      map['technician_name'] = Variable<String>(technicianName.value);
    }
    if (authProvider.present) {
      map['auth_provider'] = Variable<String>(authProvider.value);
    }
    if (tokenExpiresAt.present) {
      map['token_expires_at'] = Variable<String>(tokenExpiresAt.value);
    }
    if (lastOnlineAuthAt.present) {
      map['last_online_auth_at'] = Variable<String>(lastOnlineAuthAt.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<int>(isActive.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TechnicianSessionsCompanion(')
          ..write('technicianId: $technicianId, ')
          ..write('technicianEmail: $technicianEmail, ')
          ..write('technicianName: $technicianName, ')
          ..write('authProvider: $authProvider, ')
          ..write('tokenExpiresAt: $tokenExpiresAt, ')
          ..write('lastOnlineAuthAt: $lastOnlineAuthAt, ')
          ..write('isActive: $isActive, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSettingsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => id.equals(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _syncAdapterModeMeta = const VerificationMeta(
    'syncAdapterMode',
  );
  @override
  late final GeneratedColumn<String> syncAdapterMode = GeneratedColumn<String>(
    'sync_adapter_mode',
    aliasedName,
    false,
    check: () => syncAdapterMode.isIn(const <String>[
      'supabase_staging',
      'direct_server',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('supabase_staging'),
  );
  static const VerificationMeta _directServerBaseUrlMeta =
      const VerificationMeta('directServerBaseUrl');
  @override
  late final GeneratedColumn<String> directServerBaseUrl =
      GeneratedColumn<String>(
        'direct_server_base_url',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _gpsIntervalSecMeta = const VerificationMeta(
    'gpsIntervalSec',
  );
  @override
  late final GeneratedColumn<int> gpsIntervalSec = GeneratedColumn<int>(
    'gps_interval_sec',
    aliasedName,
    false,
    check: () => ComparableExpr(gpsIntervalSec).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(10),
  );
  static const VerificationMeta _gpsDistanceFilterMMeta =
      const VerificationMeta('gpsDistanceFilterM');
  @override
  late final GeneratedColumn<double> gpsDistanceFilterM =
      GeneratedColumn<double>(
        'gps_distance_filter_m',
        aliasedName,
        false,
        check: () =>
            ComparableExpr(gpsDistanceFilterM).isBiggerOrEqualValue(0.0),
        type: DriftSqlType.double,
        requiredDuringInsert: false,
        defaultValue: const Constant(15.0),
      );
  static const VerificationMeta _photoSyncModeMeta = const VerificationMeta(
    'photoSyncMode',
  );
  @override
  late final GeneratedColumn<String> photoSyncMode = GeneratedColumn<String>(
    'photo_sync_mode',
    aliasedName,
    false,
    check: () => photoSyncMode.isIn(const <String>['auto', 'manual']),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('auto'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    syncAdapterMode,
    directServerBaseUrl,
    gpsIntervalSec,
    gpsDistanceFilterM,
    photoSyncMode,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('sync_adapter_mode')) {
      context.handle(
        _syncAdapterModeMeta,
        syncAdapterMode.isAcceptableOrUnknown(
          data['sync_adapter_mode']!,
          _syncAdapterModeMeta,
        ),
      );
    }
    if (data.containsKey('direct_server_base_url')) {
      context.handle(
        _directServerBaseUrlMeta,
        directServerBaseUrl.isAcceptableOrUnknown(
          data['direct_server_base_url']!,
          _directServerBaseUrlMeta,
        ),
      );
    }
    if (data.containsKey('gps_interval_sec')) {
      context.handle(
        _gpsIntervalSecMeta,
        gpsIntervalSec.isAcceptableOrUnknown(
          data['gps_interval_sec']!,
          _gpsIntervalSecMeta,
        ),
      );
    }
    if (data.containsKey('gps_distance_filter_m')) {
      context.handle(
        _gpsDistanceFilterMMeta,
        gpsDistanceFilterM.isAcceptableOrUnknown(
          data['gps_distance_filter_m']!,
          _gpsDistanceFilterMMeta,
        ),
      );
    }
    if (data.containsKey('photo_sync_mode')) {
      context.handle(
        _photoSyncModeMeta,
        photoSyncMode.isAcceptableOrUnknown(
          data['photo_sync_mode']!,
          _photoSyncModeMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AppSettingsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingsRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      syncAdapterMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_adapter_mode'],
      )!,
      directServerBaseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direct_server_base_url'],
      ),
      gpsIntervalSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}gps_interval_sec'],
      )!,
      gpsDistanceFilterM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}gps_distance_filter_m'],
      )!,
      photoSyncMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}photo_sync_mode'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSettingsRow extends DataClass implements Insertable<AppSettingsRow> {
  final int id;
  final String syncAdapterMode;
  final String? directServerBaseUrl;
  final int gpsIntervalSec;
  final double gpsDistanceFilterM;
  final String photoSyncMode;
  final String updatedAt;
  const AppSettingsRow({
    required this.id,
    required this.syncAdapterMode,
    this.directServerBaseUrl,
    required this.gpsIntervalSec,
    required this.gpsDistanceFilterM,
    required this.photoSyncMode,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['sync_adapter_mode'] = Variable<String>(syncAdapterMode);
    if (!nullToAbsent || directServerBaseUrl != null) {
      map['direct_server_base_url'] = Variable<String>(directServerBaseUrl);
    }
    map['gps_interval_sec'] = Variable<int>(gpsIntervalSec);
    map['gps_distance_filter_m'] = Variable<double>(gpsDistanceFilterM);
    map['photo_sync_mode'] = Variable<String>(photoSyncMode);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(
      id: Value(id),
      syncAdapterMode: Value(syncAdapterMode),
      directServerBaseUrl: directServerBaseUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(directServerBaseUrl),
      gpsIntervalSec: Value(gpsIntervalSec),
      gpsDistanceFilterM: Value(gpsDistanceFilterM),
      photoSyncMode: Value(photoSyncMode),
      updatedAt: Value(updatedAt),
    );
  }

  factory AppSettingsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingsRow(
      id: serializer.fromJson<int>(json['id']),
      syncAdapterMode: serializer.fromJson<String>(json['syncAdapterMode']),
      directServerBaseUrl: serializer.fromJson<String?>(
        json['directServerBaseUrl'],
      ),
      gpsIntervalSec: serializer.fromJson<int>(json['gpsIntervalSec']),
      gpsDistanceFilterM: serializer.fromJson<double>(
        json['gpsDistanceFilterM'],
      ),
      photoSyncMode: serializer.fromJson<String>(json['photoSyncMode']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'syncAdapterMode': serializer.toJson<String>(syncAdapterMode),
      'directServerBaseUrl': serializer.toJson<String?>(directServerBaseUrl),
      'gpsIntervalSec': serializer.toJson<int>(gpsIntervalSec),
      'gpsDistanceFilterM': serializer.toJson<double>(gpsDistanceFilterM),
      'photoSyncMode': serializer.toJson<String>(photoSyncMode),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  AppSettingsRow copyWith({
    int? id,
    String? syncAdapterMode,
    Value<String?> directServerBaseUrl = const Value.absent(),
    int? gpsIntervalSec,
    double? gpsDistanceFilterM,
    String? photoSyncMode,
    String? updatedAt,
  }) => AppSettingsRow(
    id: id ?? this.id,
    syncAdapterMode: syncAdapterMode ?? this.syncAdapterMode,
    directServerBaseUrl: directServerBaseUrl.present
        ? directServerBaseUrl.value
        : this.directServerBaseUrl,
    gpsIntervalSec: gpsIntervalSec ?? this.gpsIntervalSec,
    gpsDistanceFilterM: gpsDistanceFilterM ?? this.gpsDistanceFilterM,
    photoSyncMode: photoSyncMode ?? this.photoSyncMode,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  AppSettingsRow copyWithCompanion(AppSettingsCompanion data) {
    return AppSettingsRow(
      id: data.id.present ? data.id.value : this.id,
      syncAdapterMode: data.syncAdapterMode.present
          ? data.syncAdapterMode.value
          : this.syncAdapterMode,
      directServerBaseUrl: data.directServerBaseUrl.present
          ? data.directServerBaseUrl.value
          : this.directServerBaseUrl,
      gpsIntervalSec: data.gpsIntervalSec.present
          ? data.gpsIntervalSec.value
          : this.gpsIntervalSec,
      gpsDistanceFilterM: data.gpsDistanceFilterM.present
          ? data.gpsDistanceFilterM.value
          : this.gpsDistanceFilterM,
      photoSyncMode: data.photoSyncMode.present
          ? data.photoSyncMode.value
          : this.photoSyncMode,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsRow(')
          ..write('id: $id, ')
          ..write('syncAdapterMode: $syncAdapterMode, ')
          ..write('directServerBaseUrl: $directServerBaseUrl, ')
          ..write('gpsIntervalSec: $gpsIntervalSec, ')
          ..write('gpsDistanceFilterM: $gpsDistanceFilterM, ')
          ..write('photoSyncMode: $photoSyncMode, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    syncAdapterMode,
    directServerBaseUrl,
    gpsIntervalSec,
    gpsDistanceFilterM,
    photoSyncMode,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingsRow &&
          other.id == this.id &&
          other.syncAdapterMode == this.syncAdapterMode &&
          other.directServerBaseUrl == this.directServerBaseUrl &&
          other.gpsIntervalSec == this.gpsIntervalSec &&
          other.gpsDistanceFilterM == this.gpsDistanceFilterM &&
          other.photoSyncMode == this.photoSyncMode &&
          other.updatedAt == this.updatedAt);
}

class AppSettingsCompanion extends UpdateCompanion<AppSettingsRow> {
  final Value<int> id;
  final Value<String> syncAdapterMode;
  final Value<String?> directServerBaseUrl;
  final Value<int> gpsIntervalSec;
  final Value<double> gpsDistanceFilterM;
  final Value<String> photoSyncMode;
  final Value<String> updatedAt;
  const AppSettingsCompanion({
    this.id = const Value.absent(),
    this.syncAdapterMode = const Value.absent(),
    this.directServerBaseUrl = const Value.absent(),
    this.gpsIntervalSec = const Value.absent(),
    this.gpsDistanceFilterM = const Value.absent(),
    this.photoSyncMode = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    this.id = const Value.absent(),
    this.syncAdapterMode = const Value.absent(),
    this.directServerBaseUrl = const Value.absent(),
    this.gpsIntervalSec = const Value.absent(),
    this.gpsDistanceFilterM = const Value.absent(),
    this.photoSyncMode = const Value.absent(),
    required String updatedAt,
  }) : updatedAt = Value(updatedAt);
  static Insertable<AppSettingsRow> custom({
    Expression<int>? id,
    Expression<String>? syncAdapterMode,
    Expression<String>? directServerBaseUrl,
    Expression<int>? gpsIntervalSec,
    Expression<double>? gpsDistanceFilterM,
    Expression<String>? photoSyncMode,
    Expression<String>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (syncAdapterMode != null) 'sync_adapter_mode': syncAdapterMode,
      if (directServerBaseUrl != null)
        'direct_server_base_url': directServerBaseUrl,
      if (gpsIntervalSec != null) 'gps_interval_sec': gpsIntervalSec,
      if (gpsDistanceFilterM != null)
        'gps_distance_filter_m': gpsDistanceFilterM,
      if (photoSyncMode != null) 'photo_sync_mode': photoSyncMode,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  AppSettingsCompanion copyWith({
    Value<int>? id,
    Value<String>? syncAdapterMode,
    Value<String?>? directServerBaseUrl,
    Value<int>? gpsIntervalSec,
    Value<double>? gpsDistanceFilterM,
    Value<String>? photoSyncMode,
    Value<String>? updatedAt,
  }) {
    return AppSettingsCompanion(
      id: id ?? this.id,
      syncAdapterMode: syncAdapterMode ?? this.syncAdapterMode,
      directServerBaseUrl: directServerBaseUrl ?? this.directServerBaseUrl,
      gpsIntervalSec: gpsIntervalSec ?? this.gpsIntervalSec,
      gpsDistanceFilterM: gpsDistanceFilterM ?? this.gpsDistanceFilterM,
      photoSyncMode: photoSyncMode ?? this.photoSyncMode,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (syncAdapterMode.present) {
      map['sync_adapter_mode'] = Variable<String>(syncAdapterMode.value);
    }
    if (directServerBaseUrl.present) {
      map['direct_server_base_url'] = Variable<String>(
        directServerBaseUrl.value,
      );
    }
    if (gpsIntervalSec.present) {
      map['gps_interval_sec'] = Variable<int>(gpsIntervalSec.value);
    }
    if (gpsDistanceFilterM.present) {
      map['gps_distance_filter_m'] = Variable<double>(gpsDistanceFilterM.value);
    }
    if (photoSyncMode.present) {
      map['photo_sync_mode'] = Variable<String>(photoSyncMode.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('id: $id, ')
          ..write('syncAdapterMode: $syncAdapterMode, ')
          ..write('directServerBaseUrl: $directServerBaseUrl, ')
          ..write('gpsIntervalSec: $gpsIntervalSec, ')
          ..write('gpsDistanceFilterM: $gpsDistanceFilterM, ')
          ..write('photoSyncMode: $photoSyncMode, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $ReferenceRoutesTable extends ReferenceRoutes
    with TableInfo<$ReferenceRoutesTable, ReferenceRouteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReferenceRoutesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceFormatMeta = const VerificationMeta(
    'sourceFormat',
  );
  @override
  late final GeneratedColumn<String> sourceFormat = GeneratedColumn<String>(
    'source_format',
    aliasedName,
    false,
    check: () => sourceFormat.isIn(const <String>['kml', 'geojson', 'csv']),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalFileNameMeta = const VerificationMeta(
    'originalFileName',
  );
  @override
  late final GeneratedColumn<String> originalFileName = GeneratedColumn<String>(
    'original_file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _polylinesJsonMeta = const VerificationMeta(
    'polylinesJson',
  );
  @override
  late final GeneratedColumn<String> polylinesJson = GeneratedColumn<String>(
    'polylines_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _waypointCountMeta = const VerificationMeta(
    'waypointCount',
  );
  @override
  late final GeneratedColumn<int> waypointCount = GeneratedColumn<int>(
    'waypoint_count',
    aliasedName,
    false,
    check: () => ComparableExpr(waypointCount).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _minLatMeta = const VerificationMeta('minLat');
  @override
  late final GeneratedColumn<double> minLat = GeneratedColumn<double>(
    'min_lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxLatMeta = const VerificationMeta('maxLat');
  @override
  late final GeneratedColumn<double> maxLat = GeneratedColumn<double>(
    'max_lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _minLngMeta = const VerificationMeta('minLng');
  @override
  late final GeneratedColumn<double> minLng = GeneratedColumn<double>(
    'min_lng',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxLngMeta = const VerificationMeta('maxLng');
  @override
  late final GeneratedColumn<double> maxLng = GeneratedColumn<double>(
    'max_lng',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<String> importedAt = GeneratedColumn<String>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    sourceFormat,
    originalFileName,
    polylinesJson,
    waypointCount,
    minLat,
    maxLat,
    minLng,
    maxLng,
    importedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reference_routes';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReferenceRouteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('source_format')) {
      context.handle(
        _sourceFormatMeta,
        sourceFormat.isAcceptableOrUnknown(
          data['source_format']!,
          _sourceFormatMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sourceFormatMeta);
    }
    if (data.containsKey('original_file_name')) {
      context.handle(
        _originalFileNameMeta,
        originalFileName.isAcceptableOrUnknown(
          data['original_file_name']!,
          _originalFileNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalFileNameMeta);
    }
    if (data.containsKey('polylines_json')) {
      context.handle(
        _polylinesJsonMeta,
        polylinesJson.isAcceptableOrUnknown(
          data['polylines_json']!,
          _polylinesJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_polylinesJsonMeta);
    }
    if (data.containsKey('waypoint_count')) {
      context.handle(
        _waypointCountMeta,
        waypointCount.isAcceptableOrUnknown(
          data['waypoint_count']!,
          _waypointCountMeta,
        ),
      );
    }
    if (data.containsKey('min_lat')) {
      context.handle(
        _minLatMeta,
        minLat.isAcceptableOrUnknown(data['min_lat']!, _minLatMeta),
      );
    } else if (isInserting) {
      context.missing(_minLatMeta);
    }
    if (data.containsKey('max_lat')) {
      context.handle(
        _maxLatMeta,
        maxLat.isAcceptableOrUnknown(data['max_lat']!, _maxLatMeta),
      );
    } else if (isInserting) {
      context.missing(_maxLatMeta);
    }
    if (data.containsKey('min_lng')) {
      context.handle(
        _minLngMeta,
        minLng.isAcceptableOrUnknown(data['min_lng']!, _minLngMeta),
      );
    } else if (isInserting) {
      context.missing(_minLngMeta);
    }
    if (data.containsKey('max_lng')) {
      context.handle(
        _maxLngMeta,
        maxLng.isAcceptableOrUnknown(data['max_lng']!, _maxLngMeta),
      );
    } else if (isInserting) {
      context.missing(_maxLngMeta);
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReferenceRouteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReferenceRouteRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sourceFormat: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_format'],
      )!,
      originalFileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_file_name'],
      )!,
      polylinesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}polylines_json'],
      )!,
      waypointCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}waypoint_count'],
      )!,
      minLat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}min_lat'],
      )!,
      maxLat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}max_lat'],
      )!,
      minLng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}min_lng'],
      )!,
      maxLng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}max_lng'],
      )!,
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}imported_at'],
      )!,
    );
  }

  @override
  $ReferenceRoutesTable createAlias(String alias) {
    return $ReferenceRoutesTable(attachedDatabase, alias);
  }
}

class ReferenceRouteRow extends DataClass
    implements Insertable<ReferenceRouteRow> {
  final String id;
  final String name;
  final String sourceFormat;
  final String originalFileName;
  final String polylinesJson;
  final int waypointCount;
  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;
  final String importedAt;
  const ReferenceRouteRow({
    required this.id,
    required this.name,
    required this.sourceFormat,
    required this.originalFileName,
    required this.polylinesJson,
    required this.waypointCount,
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
    required this.importedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['source_format'] = Variable<String>(sourceFormat);
    map['original_file_name'] = Variable<String>(originalFileName);
    map['polylines_json'] = Variable<String>(polylinesJson);
    map['waypoint_count'] = Variable<int>(waypointCount);
    map['min_lat'] = Variable<double>(minLat);
    map['max_lat'] = Variable<double>(maxLat);
    map['min_lng'] = Variable<double>(minLng);
    map['max_lng'] = Variable<double>(maxLng);
    map['imported_at'] = Variable<String>(importedAt);
    return map;
  }

  ReferenceRoutesCompanion toCompanion(bool nullToAbsent) {
    return ReferenceRoutesCompanion(
      id: Value(id),
      name: Value(name),
      sourceFormat: Value(sourceFormat),
      originalFileName: Value(originalFileName),
      polylinesJson: Value(polylinesJson),
      waypointCount: Value(waypointCount),
      minLat: Value(minLat),
      maxLat: Value(maxLat),
      minLng: Value(minLng),
      maxLng: Value(maxLng),
      importedAt: Value(importedAt),
    );
  }

  factory ReferenceRouteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReferenceRouteRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      sourceFormat: serializer.fromJson<String>(json['sourceFormat']),
      originalFileName: serializer.fromJson<String>(json['originalFileName']),
      polylinesJson: serializer.fromJson<String>(json['polylinesJson']),
      waypointCount: serializer.fromJson<int>(json['waypointCount']),
      minLat: serializer.fromJson<double>(json['minLat']),
      maxLat: serializer.fromJson<double>(json['maxLat']),
      minLng: serializer.fromJson<double>(json['minLng']),
      maxLng: serializer.fromJson<double>(json['maxLng']),
      importedAt: serializer.fromJson<String>(json['importedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'sourceFormat': serializer.toJson<String>(sourceFormat),
      'originalFileName': serializer.toJson<String>(originalFileName),
      'polylinesJson': serializer.toJson<String>(polylinesJson),
      'waypointCount': serializer.toJson<int>(waypointCount),
      'minLat': serializer.toJson<double>(minLat),
      'maxLat': serializer.toJson<double>(maxLat),
      'minLng': serializer.toJson<double>(minLng),
      'maxLng': serializer.toJson<double>(maxLng),
      'importedAt': serializer.toJson<String>(importedAt),
    };
  }

  ReferenceRouteRow copyWith({
    String? id,
    String? name,
    String? sourceFormat,
    String? originalFileName,
    String? polylinesJson,
    int? waypointCount,
    double? minLat,
    double? maxLat,
    double? minLng,
    double? maxLng,
    String? importedAt,
  }) => ReferenceRouteRow(
    id: id ?? this.id,
    name: name ?? this.name,
    sourceFormat: sourceFormat ?? this.sourceFormat,
    originalFileName: originalFileName ?? this.originalFileName,
    polylinesJson: polylinesJson ?? this.polylinesJson,
    waypointCount: waypointCount ?? this.waypointCount,
    minLat: minLat ?? this.minLat,
    maxLat: maxLat ?? this.maxLat,
    minLng: minLng ?? this.minLng,
    maxLng: maxLng ?? this.maxLng,
    importedAt: importedAt ?? this.importedAt,
  );
  ReferenceRouteRow copyWithCompanion(ReferenceRoutesCompanion data) {
    return ReferenceRouteRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      sourceFormat: data.sourceFormat.present
          ? data.sourceFormat.value
          : this.sourceFormat,
      originalFileName: data.originalFileName.present
          ? data.originalFileName.value
          : this.originalFileName,
      polylinesJson: data.polylinesJson.present
          ? data.polylinesJson.value
          : this.polylinesJson,
      waypointCount: data.waypointCount.present
          ? data.waypointCount.value
          : this.waypointCount,
      minLat: data.minLat.present ? data.minLat.value : this.minLat,
      maxLat: data.maxLat.present ? data.maxLat.value : this.maxLat,
      minLng: data.minLng.present ? data.minLng.value : this.minLng,
      maxLng: data.maxLng.present ? data.maxLng.value : this.maxLng,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReferenceRouteRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('sourceFormat: $sourceFormat, ')
          ..write('originalFileName: $originalFileName, ')
          ..write('polylinesJson: $polylinesJson, ')
          ..write('waypointCount: $waypointCount, ')
          ..write('minLat: $minLat, ')
          ..write('maxLat: $maxLat, ')
          ..write('minLng: $minLng, ')
          ..write('maxLng: $maxLng, ')
          ..write('importedAt: $importedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    sourceFormat,
    originalFileName,
    polylinesJson,
    waypointCount,
    minLat,
    maxLat,
    minLng,
    maxLng,
    importedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReferenceRouteRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.sourceFormat == this.sourceFormat &&
          other.originalFileName == this.originalFileName &&
          other.polylinesJson == this.polylinesJson &&
          other.waypointCount == this.waypointCount &&
          other.minLat == this.minLat &&
          other.maxLat == this.maxLat &&
          other.minLng == this.minLng &&
          other.maxLng == this.maxLng &&
          other.importedAt == this.importedAt);
}

class ReferenceRoutesCompanion extends UpdateCompanion<ReferenceRouteRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> sourceFormat;
  final Value<String> originalFileName;
  final Value<String> polylinesJson;
  final Value<int> waypointCount;
  final Value<double> minLat;
  final Value<double> maxLat;
  final Value<double> minLng;
  final Value<double> maxLng;
  final Value<String> importedAt;
  final Value<int> rowid;
  const ReferenceRoutesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.sourceFormat = const Value.absent(),
    this.originalFileName = const Value.absent(),
    this.polylinesJson = const Value.absent(),
    this.waypointCount = const Value.absent(),
    this.minLat = const Value.absent(),
    this.maxLat = const Value.absent(),
    this.minLng = const Value.absent(),
    this.maxLng = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReferenceRoutesCompanion.insert({
    required String id,
    required String name,
    required String sourceFormat,
    required String originalFileName,
    required String polylinesJson,
    this.waypointCount = const Value.absent(),
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
    required String importedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       sourceFormat = Value(sourceFormat),
       originalFileName = Value(originalFileName),
       polylinesJson = Value(polylinesJson),
       minLat = Value(minLat),
       maxLat = Value(maxLat),
       minLng = Value(minLng),
       maxLng = Value(maxLng),
       importedAt = Value(importedAt);
  static Insertable<ReferenceRouteRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? sourceFormat,
    Expression<String>? originalFileName,
    Expression<String>? polylinesJson,
    Expression<int>? waypointCount,
    Expression<double>? minLat,
    Expression<double>? maxLat,
    Expression<double>? minLng,
    Expression<double>? maxLng,
    Expression<String>? importedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (sourceFormat != null) 'source_format': sourceFormat,
      if (originalFileName != null) 'original_file_name': originalFileName,
      if (polylinesJson != null) 'polylines_json': polylinesJson,
      if (waypointCount != null) 'waypoint_count': waypointCount,
      if (minLat != null) 'min_lat': minLat,
      if (maxLat != null) 'max_lat': maxLat,
      if (minLng != null) 'min_lng': minLng,
      if (maxLng != null) 'max_lng': maxLng,
      if (importedAt != null) 'imported_at': importedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReferenceRoutesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? sourceFormat,
    Value<String>? originalFileName,
    Value<String>? polylinesJson,
    Value<int>? waypointCount,
    Value<double>? minLat,
    Value<double>? maxLat,
    Value<double>? minLng,
    Value<double>? maxLng,
    Value<String>? importedAt,
    Value<int>? rowid,
  }) {
    return ReferenceRoutesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      sourceFormat: sourceFormat ?? this.sourceFormat,
      originalFileName: originalFileName ?? this.originalFileName,
      polylinesJson: polylinesJson ?? this.polylinesJson,
      waypointCount: waypointCount ?? this.waypointCount,
      minLat: minLat ?? this.minLat,
      maxLat: maxLat ?? this.maxLat,
      minLng: minLng ?? this.minLng,
      maxLng: maxLng ?? this.maxLng,
      importedAt: importedAt ?? this.importedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sourceFormat.present) {
      map['source_format'] = Variable<String>(sourceFormat.value);
    }
    if (originalFileName.present) {
      map['original_file_name'] = Variable<String>(originalFileName.value);
    }
    if (polylinesJson.present) {
      map['polylines_json'] = Variable<String>(polylinesJson.value);
    }
    if (waypointCount.present) {
      map['waypoint_count'] = Variable<int>(waypointCount.value);
    }
    if (minLat.present) {
      map['min_lat'] = Variable<double>(minLat.value);
    }
    if (maxLat.present) {
      map['max_lat'] = Variable<double>(maxLat.value);
    }
    if (minLng.present) {
      map['min_lng'] = Variable<double>(minLng.value);
    }
    if (maxLng.present) {
      map['max_lng'] = Variable<double>(maxLng.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<String>(importedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReferenceRoutesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('sourceFormat: $sourceFormat, ')
          ..write('originalFileName: $originalFileName, ')
          ..write('polylinesJson: $polylinesJson, ')
          ..write('waypointCount: $waypointCount, ')
          ..write('minLat: $minLat, ')
          ..write('maxLat: $maxLat, ')
          ..write('minLng: $minLng, ')
          ..write('maxLng: $maxLng, ')
          ..write('importedAt: $importedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReferenceWaypointsTable extends ReferenceWaypoints
    with TableInfo<$ReferenceWaypointsTable, ReferenceWaypointRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReferenceWaypointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routeIdMeta = const VerificationMeta(
    'routeId',
  );
  @override
  late final GeneratedColumn<String> routeId = GeneratedColumn<String>(
    'route_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES reference_routes (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _sequenceNoMeta = const VerificationMeta(
    'sequenceNo',
  );
  @override
  late final GeneratedColumn<int> sequenceNo = GeneratedColumn<int>(
    'sequence_no',
    aliasedName,
    false,
    check: () => ComparableExpr(sequenceNo).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _waypointTypeMeta = const VerificationMeta(
    'waypointType',
  );
  @override
  late final GeneratedColumn<String> waypointType = GeneratedColumn<String>(
    'waypoint_type',
    aliasedName,
    false,
    check: () => waypointType.isIn(const <String>[
      'pole',
      'splice_closure',
      'station',
      'waypoint',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('waypoint'),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    check: () => ComparableExpr(latitude).isBetweenValues(-90.0, 90.0),
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    check: () => ComparableExpr(longitude).isBetweenValues(-180.0, 180.0),
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _altitudeMeta = const VerificationMeta(
    'altitude',
  );
  @override
  late final GeneratedColumn<double> altitude = GeneratedColumn<double>(
    'altitude',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    routeId,
    sequenceNo,
    name,
    waypointType,
    note,
    latitude,
    longitude,
    altitude,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reference_waypoints';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReferenceWaypointRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('route_id')) {
      context.handle(
        _routeIdMeta,
        routeId.isAcceptableOrUnknown(data['route_id']!, _routeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_routeIdMeta);
    }
    if (data.containsKey('sequence_no')) {
      context.handle(
        _sequenceNoMeta,
        sequenceNo.isAcceptableOrUnknown(data['sequence_no']!, _sequenceNoMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceNoMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('waypoint_type')) {
      context.handle(
        _waypointTypeMeta,
        waypointType.isAcceptableOrUnknown(
          data['waypoint_type']!,
          _waypointTypeMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('altitude')) {
      context.handle(
        _altitudeMeta,
        altitude.isAcceptableOrUnknown(data['altitude']!, _altitudeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReferenceWaypointRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReferenceWaypointRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      routeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route_id'],
      )!,
      sequenceNo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence_no'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
      waypointType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}waypoint_type'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
      altitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude'],
      ),
    );
  }

  @override
  $ReferenceWaypointsTable createAlias(String alias) {
    return $ReferenceWaypointsTable(attachedDatabase, alias);
  }
}

class ReferenceWaypointRow extends DataClass
    implements Insertable<ReferenceWaypointRow> {
  final String id;
  final String routeId;
  final int sequenceNo;
  final String? name;
  final String waypointType;
  final String? note;
  final double latitude;
  final double longitude;
  final double? altitude;
  const ReferenceWaypointRow({
    required this.id,
    required this.routeId,
    required this.sequenceNo,
    this.name,
    required this.waypointType,
    this.note,
    required this.latitude,
    required this.longitude,
    this.altitude,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['route_id'] = Variable<String>(routeId);
    map['sequence_no'] = Variable<int>(sequenceNo);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    map['waypoint_type'] = Variable<String>(waypointType);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    if (!nullToAbsent || altitude != null) {
      map['altitude'] = Variable<double>(altitude);
    }
    return map;
  }

  ReferenceWaypointsCompanion toCompanion(bool nullToAbsent) {
    return ReferenceWaypointsCompanion(
      id: Value(id),
      routeId: Value(routeId),
      sequenceNo: Value(sequenceNo),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      waypointType: Value(waypointType),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      latitude: Value(latitude),
      longitude: Value(longitude),
      altitude: altitude == null && nullToAbsent
          ? const Value.absent()
          : Value(altitude),
    );
  }

  factory ReferenceWaypointRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReferenceWaypointRow(
      id: serializer.fromJson<String>(json['id']),
      routeId: serializer.fromJson<String>(json['routeId']),
      sequenceNo: serializer.fromJson<int>(json['sequenceNo']),
      name: serializer.fromJson<String?>(json['name']),
      waypointType: serializer.fromJson<String>(json['waypointType']),
      note: serializer.fromJson<String?>(json['note']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      altitude: serializer.fromJson<double?>(json['altitude']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'routeId': serializer.toJson<String>(routeId),
      'sequenceNo': serializer.toJson<int>(sequenceNo),
      'name': serializer.toJson<String?>(name),
      'waypointType': serializer.toJson<String>(waypointType),
      'note': serializer.toJson<String?>(note),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'altitude': serializer.toJson<double?>(altitude),
    };
  }

  ReferenceWaypointRow copyWith({
    String? id,
    String? routeId,
    int? sequenceNo,
    Value<String?> name = const Value.absent(),
    String? waypointType,
    Value<String?> note = const Value.absent(),
    double? latitude,
    double? longitude,
    Value<double?> altitude = const Value.absent(),
  }) => ReferenceWaypointRow(
    id: id ?? this.id,
    routeId: routeId ?? this.routeId,
    sequenceNo: sequenceNo ?? this.sequenceNo,
    name: name.present ? name.value : this.name,
    waypointType: waypointType ?? this.waypointType,
    note: note.present ? note.value : this.note,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    altitude: altitude.present ? altitude.value : this.altitude,
  );
  ReferenceWaypointRow copyWithCompanion(ReferenceWaypointsCompanion data) {
    return ReferenceWaypointRow(
      id: data.id.present ? data.id.value : this.id,
      routeId: data.routeId.present ? data.routeId.value : this.routeId,
      sequenceNo: data.sequenceNo.present
          ? data.sequenceNo.value
          : this.sequenceNo,
      name: data.name.present ? data.name.value : this.name,
      waypointType: data.waypointType.present
          ? data.waypointType.value
          : this.waypointType,
      note: data.note.present ? data.note.value : this.note,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      altitude: data.altitude.present ? data.altitude.value : this.altitude,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReferenceWaypointRow(')
          ..write('id: $id, ')
          ..write('routeId: $routeId, ')
          ..write('sequenceNo: $sequenceNo, ')
          ..write('name: $name, ')
          ..write('waypointType: $waypointType, ')
          ..write('note: $note, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    routeId,
    sequenceNo,
    name,
    waypointType,
    note,
    latitude,
    longitude,
    altitude,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReferenceWaypointRow &&
          other.id == this.id &&
          other.routeId == this.routeId &&
          other.sequenceNo == this.sequenceNo &&
          other.name == this.name &&
          other.waypointType == this.waypointType &&
          other.note == this.note &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.altitude == this.altitude);
}

class ReferenceWaypointsCompanion
    extends UpdateCompanion<ReferenceWaypointRow> {
  final Value<String> id;
  final Value<String> routeId;
  final Value<int> sequenceNo;
  final Value<String?> name;
  final Value<String> waypointType;
  final Value<String?> note;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<double?> altitude;
  final Value<int> rowid;
  const ReferenceWaypointsCompanion({
    this.id = const Value.absent(),
    this.routeId = const Value.absent(),
    this.sequenceNo = const Value.absent(),
    this.name = const Value.absent(),
    this.waypointType = const Value.absent(),
    this.note = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.altitude = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReferenceWaypointsCompanion.insert({
    required String id,
    required String routeId,
    required int sequenceNo,
    this.name = const Value.absent(),
    this.waypointType = const Value.absent(),
    this.note = const Value.absent(),
    required double latitude,
    required double longitude,
    this.altitude = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       routeId = Value(routeId),
       sequenceNo = Value(sequenceNo),
       latitude = Value(latitude),
       longitude = Value(longitude);
  static Insertable<ReferenceWaypointRow> custom({
    Expression<String>? id,
    Expression<String>? routeId,
    Expression<int>? sequenceNo,
    Expression<String>? name,
    Expression<String>? waypointType,
    Expression<String>? note,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<double>? altitude,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routeId != null) 'route_id': routeId,
      if (sequenceNo != null) 'sequence_no': sequenceNo,
      if (name != null) 'name': name,
      if (waypointType != null) 'waypoint_type': waypointType,
      if (note != null) 'note': note,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (altitude != null) 'altitude': altitude,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReferenceWaypointsCompanion copyWith({
    Value<String>? id,
    Value<String>? routeId,
    Value<int>? sequenceNo,
    Value<String?>? name,
    Value<String>? waypointType,
    Value<String?>? note,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<double?>? altitude,
    Value<int>? rowid,
  }) {
    return ReferenceWaypointsCompanion(
      id: id ?? this.id,
      routeId: routeId ?? this.routeId,
      sequenceNo: sequenceNo ?? this.sequenceNo,
      name: name ?? this.name,
      waypointType: waypointType ?? this.waypointType,
      note: note ?? this.note,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitude: altitude ?? this.altitude,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (routeId.present) {
      map['route_id'] = Variable<String>(routeId.value);
    }
    if (sequenceNo.present) {
      map['sequence_no'] = Variable<int>(sequenceNo.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (waypointType.present) {
      map['waypoint_type'] = Variable<String>(waypointType.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (altitude.present) {
      map['altitude'] = Variable<double>(altitude.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReferenceWaypointsCompanion(')
          ..write('id: $id, ')
          ..write('routeId: $routeId, ')
          ..write('sequenceNo: $sequenceNo, ')
          ..write('name: $name, ')
          ..write('waypointType: $waypointType, ')
          ..write('note: $note, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PatrolSessionsTable extends PatrolSessions
    with TableInfo<$PatrolSessionsTable, PatrolSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PatrolSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _technicianIdMeta = const VerificationMeta(
    'technicianId',
  );
  @override
  late final GeneratedColumn<String> technicianId = GeneratedColumn<String>(
    'technician_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _technicianEmailMeta = const VerificationMeta(
    'technicianEmail',
  );
  @override
  late final GeneratedColumn<String> technicianEmail = GeneratedColumn<String>(
    'technician_email',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _technicianNameMeta = const VerificationMeta(
    'technicianName',
  );
  @override
  late final GeneratedColumn<String> technicianName = GeneratedColumn<String>(
    'technician_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routeCodeMeta = const VerificationMeta(
    'routeCode',
  );
  @override
  late final GeneratedColumn<String> routeCode = GeneratedColumn<String>(
    'route_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _patrolNameMeta = const VerificationMeta(
    'patrolName',
  );
  @override
  late final GeneratedColumn<String> patrolName = GeneratedColumn<String>(
    'patrol_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _initialNoteMeta = const VerificationMeta(
    'initialNote',
  );
  @override
  late final GeneratedColumn<String> initialNote = GeneratedColumn<String>(
    'initial_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _referenceRouteIdMeta = const VerificationMeta(
    'referenceRouteId',
  );
  @override
  late final GeneratedColumn<String> referenceRouteId = GeneratedColumn<String>(
    'reference_route_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES reference_routes (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _referenceRouteNameMeta =
      const VerificationMeta('referenceRouteName');
  @override
  late final GeneratedColumn<String> referenceRouteName =
      GeneratedColumn<String>(
        'reference_route_name',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    check: () => status.isIn(const <String>[
      'active',
      'paused',
      'ended_local',
      'completed',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _gpsIntervalSecMeta = const VerificationMeta(
    'gpsIntervalSec',
  );
  @override
  late final GeneratedColumn<int> gpsIntervalSec = GeneratedColumn<int>(
    'gps_interval_sec',
    aliasedName,
    false,
    check: () => ComparableExpr(gpsIntervalSec).isBiggerThanValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(10),
  );
  static const VerificationMeta _gpsDistanceFilterMMeta =
      const VerificationMeta('gpsDistanceFilterM');
  @override
  late final GeneratedColumn<double> gpsDistanceFilterM =
      GeneratedColumn<double>(
        'gps_distance_filter_m',
        aliasedName,
        false,
        check: () =>
            ComparableExpr(gpsDistanceFilterM).isBiggerOrEqualValue(0.0),
        type: DriftSqlType.double,
        requiredDuringInsert: false,
        defaultValue: const Constant(15.0),
      );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<String> startedAt = GeneratedColumn<String>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pausedAtMeta = const VerificationMeta(
    'pausedAt',
  );
  @override
  late final GeneratedColumn<String> pausedAt = GeneratedColumn<String>(
    'paused_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<String> endedAt = GeneratedColumn<String>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeDurationSecMeta = const VerificationMeta(
    'activeDurationSec',
  );
  @override
  late final GeneratedColumn<int> activeDurationSec = GeneratedColumn<int>(
    'active_duration_sec',
    aliasedName,
    false,
    check: () => ComparableExpr(activeDurationSec).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalDistanceMMeta = const VerificationMeta(
    'totalDistanceM',
  );
  @override
  late final GeneratedColumn<double> totalDistanceM = GeneratedColumn<double>(
    'total_distance_m',
    aliasedName,
    false,
    check: () => ComparableExpr(totalDistanceM).isBiggerOrEqualValue(0.0),
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _currentSegmentIndexMeta =
      const VerificationMeta('currentSegmentIndex');
  @override
  late final GeneratedColumn<int> currentSegmentIndex = GeneratedColumn<int>(
    'current_segment_index',
    aliasedName,
    false,
    check: () => ComparableExpr(currentSegmentIndex).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _summaryNoteMeta = const VerificationMeta(
    'summaryNote',
  );
  @override
  late final GeneratedColumn<String> summaryNote = GeneratedColumn<String>(
    'summary_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _submittedAtMeta = const VerificationMeta(
    'submittedAt',
  );
  @override
  late final GeneratedColumn<String> submittedAt = GeneratedColumn<String>(
    'submitted_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    check: () => syncStatus.isIn(const <String>[
      'pending',
      'syncing',
      'synced',
      'failed',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _lastSyncErrorMeta = const VerificationMeta(
    'lastSyncError',
  );
  @override
  late final GeneratedColumn<String> lastSyncError = GeneratedColumn<String>(
    'last_sync_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    technicianId,
    technicianEmail,
    technicianName,
    routeCode,
    patrolName,
    initialNote,
    referenceRouteId,
    referenceRouteName,
    status,
    gpsIntervalSec,
    gpsDistanceFilterM,
    startedAt,
    pausedAt,
    endedAt,
    activeDurationSec,
    totalDistanceM,
    currentSegmentIndex,
    summaryNote,
    submittedAt,
    syncStatus,
    lastSyncError,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'patrol_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<PatrolSessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('technician_id')) {
      context.handle(
        _technicianIdMeta,
        technicianId.isAcceptableOrUnknown(
          data['technician_id']!,
          _technicianIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianIdMeta);
    }
    if (data.containsKey('technician_email')) {
      context.handle(
        _technicianEmailMeta,
        technicianEmail.isAcceptableOrUnknown(
          data['technician_email']!,
          _technicianEmailMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianEmailMeta);
    }
    if (data.containsKey('technician_name')) {
      context.handle(
        _technicianNameMeta,
        technicianName.isAcceptableOrUnknown(
          data['technician_name']!,
          _technicianNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianNameMeta);
    }
    if (data.containsKey('route_code')) {
      context.handle(
        _routeCodeMeta,
        routeCode.isAcceptableOrUnknown(data['route_code']!, _routeCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_routeCodeMeta);
    }
    if (data.containsKey('patrol_name')) {
      context.handle(
        _patrolNameMeta,
        patrolName.isAcceptableOrUnknown(data['patrol_name']!, _patrolNameMeta),
      );
    } else if (isInserting) {
      context.missing(_patrolNameMeta);
    }
    if (data.containsKey('initial_note')) {
      context.handle(
        _initialNoteMeta,
        initialNote.isAcceptableOrUnknown(
          data['initial_note']!,
          _initialNoteMeta,
        ),
      );
    }
    if (data.containsKey('reference_route_id')) {
      context.handle(
        _referenceRouteIdMeta,
        referenceRouteId.isAcceptableOrUnknown(
          data['reference_route_id']!,
          _referenceRouteIdMeta,
        ),
      );
    }
    if (data.containsKey('reference_route_name')) {
      context.handle(
        _referenceRouteNameMeta,
        referenceRouteName.isAcceptableOrUnknown(
          data['reference_route_name']!,
          _referenceRouteNameMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('gps_interval_sec')) {
      context.handle(
        _gpsIntervalSecMeta,
        gpsIntervalSec.isAcceptableOrUnknown(
          data['gps_interval_sec']!,
          _gpsIntervalSecMeta,
        ),
      );
    }
    if (data.containsKey('gps_distance_filter_m')) {
      context.handle(
        _gpsDistanceFilterMMeta,
        gpsDistanceFilterM.isAcceptableOrUnknown(
          data['gps_distance_filter_m']!,
          _gpsDistanceFilterMMeta,
        ),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('paused_at')) {
      context.handle(
        _pausedAtMeta,
        pausedAt.isAcceptableOrUnknown(data['paused_at']!, _pausedAtMeta),
      );
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('active_duration_sec')) {
      context.handle(
        _activeDurationSecMeta,
        activeDurationSec.isAcceptableOrUnknown(
          data['active_duration_sec']!,
          _activeDurationSecMeta,
        ),
      );
    }
    if (data.containsKey('total_distance_m')) {
      context.handle(
        _totalDistanceMMeta,
        totalDistanceM.isAcceptableOrUnknown(
          data['total_distance_m']!,
          _totalDistanceMMeta,
        ),
      );
    }
    if (data.containsKey('current_segment_index')) {
      context.handle(
        _currentSegmentIndexMeta,
        currentSegmentIndex.isAcceptableOrUnknown(
          data['current_segment_index']!,
          _currentSegmentIndexMeta,
        ),
      );
    }
    if (data.containsKey('summary_note')) {
      context.handle(
        _summaryNoteMeta,
        summaryNote.isAcceptableOrUnknown(
          data['summary_note']!,
          _summaryNoteMeta,
        ),
      );
    }
    if (data.containsKey('submitted_at')) {
      context.handle(
        _submittedAtMeta,
        submittedAt.isAcceptableOrUnknown(
          data['submitted_at']!,
          _submittedAtMeta,
        ),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('last_sync_error')) {
      context.handle(
        _lastSyncErrorMeta,
        lastSyncError.isAcceptableOrUnknown(
          data['last_sync_error']!,
          _lastSyncErrorMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PatrolSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PatrolSessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      technicianId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_id'],
      )!,
      technicianEmail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_email'],
      )!,
      technicianName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_name'],
      )!,
      routeCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route_code'],
      )!,
      patrolName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}patrol_name'],
      )!,
      initialNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}initial_note'],
      ),
      referenceRouteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reference_route_id'],
      ),
      referenceRouteName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reference_route_name'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      gpsIntervalSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}gps_interval_sec'],
      )!,
      gpsDistanceFilterM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}gps_distance_filter_m'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}started_at'],
      )!,
      pausedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paused_at'],
      ),
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ended_at'],
      ),
      activeDurationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_duration_sec'],
      )!,
      totalDistanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_distance_m'],
      )!,
      currentSegmentIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_segment_index'],
      )!,
      summaryNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_note'],
      ),
      submittedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}submitted_at'],
      ),
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      lastSyncError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_sync_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PatrolSessionsTable createAlias(String alias) {
    return $PatrolSessionsTable(attachedDatabase, alias);
  }
}

class PatrolSessionRow extends DataClass
    implements Insertable<PatrolSessionRow> {
  final String id;
  final String technicianId;
  final String technicianEmail;
  final String technicianName;
  final String routeCode;
  final String patrolName;
  final String? initialNote;
  final String? referenceRouteId;
  final String? referenceRouteName;
  final String status;
  final int gpsIntervalSec;
  final double gpsDistanceFilterM;
  final String startedAt;
  final String? pausedAt;
  final String? endedAt;
  final int activeDurationSec;
  final double totalDistanceM;
  final int currentSegmentIndex;
  final String? summaryNote;
  final String? submittedAt;
  final String syncStatus;
  final String? lastSyncError;
  final String createdAt;
  final String updatedAt;
  const PatrolSessionRow({
    required this.id,
    required this.technicianId,
    required this.technicianEmail,
    required this.technicianName,
    required this.routeCode,
    required this.patrolName,
    this.initialNote,
    this.referenceRouteId,
    this.referenceRouteName,
    required this.status,
    required this.gpsIntervalSec,
    required this.gpsDistanceFilterM,
    required this.startedAt,
    this.pausedAt,
    this.endedAt,
    required this.activeDurationSec,
    required this.totalDistanceM,
    required this.currentSegmentIndex,
    this.summaryNote,
    this.submittedAt,
    required this.syncStatus,
    this.lastSyncError,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['technician_id'] = Variable<String>(technicianId);
    map['technician_email'] = Variable<String>(technicianEmail);
    map['technician_name'] = Variable<String>(technicianName);
    map['route_code'] = Variable<String>(routeCode);
    map['patrol_name'] = Variable<String>(patrolName);
    if (!nullToAbsent || initialNote != null) {
      map['initial_note'] = Variable<String>(initialNote);
    }
    if (!nullToAbsent || referenceRouteId != null) {
      map['reference_route_id'] = Variable<String>(referenceRouteId);
    }
    if (!nullToAbsent || referenceRouteName != null) {
      map['reference_route_name'] = Variable<String>(referenceRouteName);
    }
    map['status'] = Variable<String>(status);
    map['gps_interval_sec'] = Variable<int>(gpsIntervalSec);
    map['gps_distance_filter_m'] = Variable<double>(gpsDistanceFilterM);
    map['started_at'] = Variable<String>(startedAt);
    if (!nullToAbsent || pausedAt != null) {
      map['paused_at'] = Variable<String>(pausedAt);
    }
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<String>(endedAt);
    }
    map['active_duration_sec'] = Variable<int>(activeDurationSec);
    map['total_distance_m'] = Variable<double>(totalDistanceM);
    map['current_segment_index'] = Variable<int>(currentSegmentIndex);
    if (!nullToAbsent || summaryNote != null) {
      map['summary_note'] = Variable<String>(summaryNote);
    }
    if (!nullToAbsent || submittedAt != null) {
      map['submitted_at'] = Variable<String>(submittedAt);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    if (!nullToAbsent || lastSyncError != null) {
      map['last_sync_error'] = Variable<String>(lastSyncError);
    }
    map['created_at'] = Variable<String>(createdAt);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  PatrolSessionsCompanion toCompanion(bool nullToAbsent) {
    return PatrolSessionsCompanion(
      id: Value(id),
      technicianId: Value(technicianId),
      technicianEmail: Value(technicianEmail),
      technicianName: Value(technicianName),
      routeCode: Value(routeCode),
      patrolName: Value(patrolName),
      initialNote: initialNote == null && nullToAbsent
          ? const Value.absent()
          : Value(initialNote),
      referenceRouteId: referenceRouteId == null && nullToAbsent
          ? const Value.absent()
          : Value(referenceRouteId),
      referenceRouteName: referenceRouteName == null && nullToAbsent
          ? const Value.absent()
          : Value(referenceRouteName),
      status: Value(status),
      gpsIntervalSec: Value(gpsIntervalSec),
      gpsDistanceFilterM: Value(gpsDistanceFilterM),
      startedAt: Value(startedAt),
      pausedAt: pausedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(pausedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      activeDurationSec: Value(activeDurationSec),
      totalDistanceM: Value(totalDistanceM),
      currentSegmentIndex: Value(currentSegmentIndex),
      summaryNote: summaryNote == null && nullToAbsent
          ? const Value.absent()
          : Value(summaryNote),
      submittedAt: submittedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(submittedAt),
      syncStatus: Value(syncStatus),
      lastSyncError: lastSyncError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncError),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PatrolSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PatrolSessionRow(
      id: serializer.fromJson<String>(json['id']),
      technicianId: serializer.fromJson<String>(json['technicianId']),
      technicianEmail: serializer.fromJson<String>(json['technicianEmail']),
      technicianName: serializer.fromJson<String>(json['technicianName']),
      routeCode: serializer.fromJson<String>(json['routeCode']),
      patrolName: serializer.fromJson<String>(json['patrolName']),
      initialNote: serializer.fromJson<String?>(json['initialNote']),
      referenceRouteId: serializer.fromJson<String?>(json['referenceRouteId']),
      referenceRouteName: serializer.fromJson<String?>(
        json['referenceRouteName'],
      ),
      status: serializer.fromJson<String>(json['status']),
      gpsIntervalSec: serializer.fromJson<int>(json['gpsIntervalSec']),
      gpsDistanceFilterM: serializer.fromJson<double>(
        json['gpsDistanceFilterM'],
      ),
      startedAt: serializer.fromJson<String>(json['startedAt']),
      pausedAt: serializer.fromJson<String?>(json['pausedAt']),
      endedAt: serializer.fromJson<String?>(json['endedAt']),
      activeDurationSec: serializer.fromJson<int>(json['activeDurationSec']),
      totalDistanceM: serializer.fromJson<double>(json['totalDistanceM']),
      currentSegmentIndex: serializer.fromJson<int>(
        json['currentSegmentIndex'],
      ),
      summaryNote: serializer.fromJson<String?>(json['summaryNote']),
      submittedAt: serializer.fromJson<String?>(json['submittedAt']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      lastSyncError: serializer.fromJson<String?>(json['lastSyncError']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'technicianId': serializer.toJson<String>(technicianId),
      'technicianEmail': serializer.toJson<String>(technicianEmail),
      'technicianName': serializer.toJson<String>(technicianName),
      'routeCode': serializer.toJson<String>(routeCode),
      'patrolName': serializer.toJson<String>(patrolName),
      'initialNote': serializer.toJson<String?>(initialNote),
      'referenceRouteId': serializer.toJson<String?>(referenceRouteId),
      'referenceRouteName': serializer.toJson<String?>(referenceRouteName),
      'status': serializer.toJson<String>(status),
      'gpsIntervalSec': serializer.toJson<int>(gpsIntervalSec),
      'gpsDistanceFilterM': serializer.toJson<double>(gpsDistanceFilterM),
      'startedAt': serializer.toJson<String>(startedAt),
      'pausedAt': serializer.toJson<String?>(pausedAt),
      'endedAt': serializer.toJson<String?>(endedAt),
      'activeDurationSec': serializer.toJson<int>(activeDurationSec),
      'totalDistanceM': serializer.toJson<double>(totalDistanceM),
      'currentSegmentIndex': serializer.toJson<int>(currentSegmentIndex),
      'summaryNote': serializer.toJson<String?>(summaryNote),
      'submittedAt': serializer.toJson<String?>(submittedAt),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'lastSyncError': serializer.toJson<String?>(lastSyncError),
      'createdAt': serializer.toJson<String>(createdAt),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  PatrolSessionRow copyWith({
    String? id,
    String? technicianId,
    String? technicianEmail,
    String? technicianName,
    String? routeCode,
    String? patrolName,
    Value<String?> initialNote = const Value.absent(),
    Value<String?> referenceRouteId = const Value.absent(),
    Value<String?> referenceRouteName = const Value.absent(),
    String? status,
    int? gpsIntervalSec,
    double? gpsDistanceFilterM,
    String? startedAt,
    Value<String?> pausedAt = const Value.absent(),
    Value<String?> endedAt = const Value.absent(),
    int? activeDurationSec,
    double? totalDistanceM,
    int? currentSegmentIndex,
    Value<String?> summaryNote = const Value.absent(),
    Value<String?> submittedAt = const Value.absent(),
    String? syncStatus,
    Value<String?> lastSyncError = const Value.absent(),
    String? createdAt,
    String? updatedAt,
  }) => PatrolSessionRow(
    id: id ?? this.id,
    technicianId: technicianId ?? this.technicianId,
    technicianEmail: technicianEmail ?? this.technicianEmail,
    technicianName: technicianName ?? this.technicianName,
    routeCode: routeCode ?? this.routeCode,
    patrolName: patrolName ?? this.patrolName,
    initialNote: initialNote.present ? initialNote.value : this.initialNote,
    referenceRouteId: referenceRouteId.present
        ? referenceRouteId.value
        : this.referenceRouteId,
    referenceRouteName: referenceRouteName.present
        ? referenceRouteName.value
        : this.referenceRouteName,
    status: status ?? this.status,
    gpsIntervalSec: gpsIntervalSec ?? this.gpsIntervalSec,
    gpsDistanceFilterM: gpsDistanceFilterM ?? this.gpsDistanceFilterM,
    startedAt: startedAt ?? this.startedAt,
    pausedAt: pausedAt.present ? pausedAt.value : this.pausedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    activeDurationSec: activeDurationSec ?? this.activeDurationSec,
    totalDistanceM: totalDistanceM ?? this.totalDistanceM,
    currentSegmentIndex: currentSegmentIndex ?? this.currentSegmentIndex,
    summaryNote: summaryNote.present ? summaryNote.value : this.summaryNote,
    submittedAt: submittedAt.present ? submittedAt.value : this.submittedAt,
    syncStatus: syncStatus ?? this.syncStatus,
    lastSyncError: lastSyncError.present
        ? lastSyncError.value
        : this.lastSyncError,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PatrolSessionRow copyWithCompanion(PatrolSessionsCompanion data) {
    return PatrolSessionRow(
      id: data.id.present ? data.id.value : this.id,
      technicianId: data.technicianId.present
          ? data.technicianId.value
          : this.technicianId,
      technicianEmail: data.technicianEmail.present
          ? data.technicianEmail.value
          : this.technicianEmail,
      technicianName: data.technicianName.present
          ? data.technicianName.value
          : this.technicianName,
      routeCode: data.routeCode.present ? data.routeCode.value : this.routeCode,
      patrolName: data.patrolName.present
          ? data.patrolName.value
          : this.patrolName,
      initialNote: data.initialNote.present
          ? data.initialNote.value
          : this.initialNote,
      referenceRouteId: data.referenceRouteId.present
          ? data.referenceRouteId.value
          : this.referenceRouteId,
      referenceRouteName: data.referenceRouteName.present
          ? data.referenceRouteName.value
          : this.referenceRouteName,
      status: data.status.present ? data.status.value : this.status,
      gpsIntervalSec: data.gpsIntervalSec.present
          ? data.gpsIntervalSec.value
          : this.gpsIntervalSec,
      gpsDistanceFilterM: data.gpsDistanceFilterM.present
          ? data.gpsDistanceFilterM.value
          : this.gpsDistanceFilterM,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      pausedAt: data.pausedAt.present ? data.pausedAt.value : this.pausedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      activeDurationSec: data.activeDurationSec.present
          ? data.activeDurationSec.value
          : this.activeDurationSec,
      totalDistanceM: data.totalDistanceM.present
          ? data.totalDistanceM.value
          : this.totalDistanceM,
      currentSegmentIndex: data.currentSegmentIndex.present
          ? data.currentSegmentIndex.value
          : this.currentSegmentIndex,
      summaryNote: data.summaryNote.present
          ? data.summaryNote.value
          : this.summaryNote,
      submittedAt: data.submittedAt.present
          ? data.submittedAt.value
          : this.submittedAt,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      lastSyncError: data.lastSyncError.present
          ? data.lastSyncError.value
          : this.lastSyncError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PatrolSessionRow(')
          ..write('id: $id, ')
          ..write('technicianId: $technicianId, ')
          ..write('technicianEmail: $technicianEmail, ')
          ..write('technicianName: $technicianName, ')
          ..write('routeCode: $routeCode, ')
          ..write('patrolName: $patrolName, ')
          ..write('initialNote: $initialNote, ')
          ..write('referenceRouteId: $referenceRouteId, ')
          ..write('referenceRouteName: $referenceRouteName, ')
          ..write('status: $status, ')
          ..write('gpsIntervalSec: $gpsIntervalSec, ')
          ..write('gpsDistanceFilterM: $gpsDistanceFilterM, ')
          ..write('startedAt: $startedAt, ')
          ..write('pausedAt: $pausedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('activeDurationSec: $activeDurationSec, ')
          ..write('totalDistanceM: $totalDistanceM, ')
          ..write('currentSegmentIndex: $currentSegmentIndex, ')
          ..write('summaryNote: $summaryNote, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('lastSyncError: $lastSyncError, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    technicianId,
    technicianEmail,
    technicianName,
    routeCode,
    patrolName,
    initialNote,
    referenceRouteId,
    referenceRouteName,
    status,
    gpsIntervalSec,
    gpsDistanceFilterM,
    startedAt,
    pausedAt,
    endedAt,
    activeDurationSec,
    totalDistanceM,
    currentSegmentIndex,
    summaryNote,
    submittedAt,
    syncStatus,
    lastSyncError,
    createdAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PatrolSessionRow &&
          other.id == this.id &&
          other.technicianId == this.technicianId &&
          other.technicianEmail == this.technicianEmail &&
          other.technicianName == this.technicianName &&
          other.routeCode == this.routeCode &&
          other.patrolName == this.patrolName &&
          other.initialNote == this.initialNote &&
          other.referenceRouteId == this.referenceRouteId &&
          other.referenceRouteName == this.referenceRouteName &&
          other.status == this.status &&
          other.gpsIntervalSec == this.gpsIntervalSec &&
          other.gpsDistanceFilterM == this.gpsDistanceFilterM &&
          other.startedAt == this.startedAt &&
          other.pausedAt == this.pausedAt &&
          other.endedAt == this.endedAt &&
          other.activeDurationSec == this.activeDurationSec &&
          other.totalDistanceM == this.totalDistanceM &&
          other.currentSegmentIndex == this.currentSegmentIndex &&
          other.summaryNote == this.summaryNote &&
          other.submittedAt == this.submittedAt &&
          other.syncStatus == this.syncStatus &&
          other.lastSyncError == this.lastSyncError &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PatrolSessionsCompanion extends UpdateCompanion<PatrolSessionRow> {
  final Value<String> id;
  final Value<String> technicianId;
  final Value<String> technicianEmail;
  final Value<String> technicianName;
  final Value<String> routeCode;
  final Value<String> patrolName;
  final Value<String?> initialNote;
  final Value<String?> referenceRouteId;
  final Value<String?> referenceRouteName;
  final Value<String> status;
  final Value<int> gpsIntervalSec;
  final Value<double> gpsDistanceFilterM;
  final Value<String> startedAt;
  final Value<String?> pausedAt;
  final Value<String?> endedAt;
  final Value<int> activeDurationSec;
  final Value<double> totalDistanceM;
  final Value<int> currentSegmentIndex;
  final Value<String?> summaryNote;
  final Value<String?> submittedAt;
  final Value<String> syncStatus;
  final Value<String?> lastSyncError;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const PatrolSessionsCompanion({
    this.id = const Value.absent(),
    this.technicianId = const Value.absent(),
    this.technicianEmail = const Value.absent(),
    this.technicianName = const Value.absent(),
    this.routeCode = const Value.absent(),
    this.patrolName = const Value.absent(),
    this.initialNote = const Value.absent(),
    this.referenceRouteId = const Value.absent(),
    this.referenceRouteName = const Value.absent(),
    this.status = const Value.absent(),
    this.gpsIntervalSec = const Value.absent(),
    this.gpsDistanceFilterM = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.pausedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.activeDurationSec = const Value.absent(),
    this.totalDistanceM = const Value.absent(),
    this.currentSegmentIndex = const Value.absent(),
    this.summaryNote = const Value.absent(),
    this.submittedAt = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.lastSyncError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PatrolSessionsCompanion.insert({
    required String id,
    required String technicianId,
    required String technicianEmail,
    required String technicianName,
    required String routeCode,
    required String patrolName,
    this.initialNote = const Value.absent(),
    this.referenceRouteId = const Value.absent(),
    this.referenceRouteName = const Value.absent(),
    this.status = const Value.absent(),
    this.gpsIntervalSec = const Value.absent(),
    this.gpsDistanceFilterM = const Value.absent(),
    required String startedAt,
    this.pausedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.activeDurationSec = const Value.absent(),
    this.totalDistanceM = const Value.absent(),
    this.currentSegmentIndex = const Value.absent(),
    this.summaryNote = const Value.absent(),
    this.submittedAt = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.lastSyncError = const Value.absent(),
    required String createdAt,
    required String updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       technicianId = Value(technicianId),
       technicianEmail = Value(technicianEmail),
       technicianName = Value(technicianName),
       routeCode = Value(routeCode),
       patrolName = Value(patrolName),
       startedAt = Value(startedAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PatrolSessionRow> custom({
    Expression<String>? id,
    Expression<String>? technicianId,
    Expression<String>? technicianEmail,
    Expression<String>? technicianName,
    Expression<String>? routeCode,
    Expression<String>? patrolName,
    Expression<String>? initialNote,
    Expression<String>? referenceRouteId,
    Expression<String>? referenceRouteName,
    Expression<String>? status,
    Expression<int>? gpsIntervalSec,
    Expression<double>? gpsDistanceFilterM,
    Expression<String>? startedAt,
    Expression<String>? pausedAt,
    Expression<String>? endedAt,
    Expression<int>? activeDurationSec,
    Expression<double>? totalDistanceM,
    Expression<int>? currentSegmentIndex,
    Expression<String>? summaryNote,
    Expression<String>? submittedAt,
    Expression<String>? syncStatus,
    Expression<String>? lastSyncError,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (technicianId != null) 'technician_id': technicianId,
      if (technicianEmail != null) 'technician_email': technicianEmail,
      if (technicianName != null) 'technician_name': technicianName,
      if (routeCode != null) 'route_code': routeCode,
      if (patrolName != null) 'patrol_name': patrolName,
      if (initialNote != null) 'initial_note': initialNote,
      if (referenceRouteId != null) 'reference_route_id': referenceRouteId,
      if (referenceRouteName != null)
        'reference_route_name': referenceRouteName,
      if (status != null) 'status': status,
      if (gpsIntervalSec != null) 'gps_interval_sec': gpsIntervalSec,
      if (gpsDistanceFilterM != null)
        'gps_distance_filter_m': gpsDistanceFilterM,
      if (startedAt != null) 'started_at': startedAt,
      if (pausedAt != null) 'paused_at': pausedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (activeDurationSec != null) 'active_duration_sec': activeDurationSec,
      if (totalDistanceM != null) 'total_distance_m': totalDistanceM,
      if (currentSegmentIndex != null)
        'current_segment_index': currentSegmentIndex,
      if (summaryNote != null) 'summary_note': summaryNote,
      if (submittedAt != null) 'submitted_at': submittedAt,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (lastSyncError != null) 'last_sync_error': lastSyncError,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PatrolSessionsCompanion copyWith({
    Value<String>? id,
    Value<String>? technicianId,
    Value<String>? technicianEmail,
    Value<String>? technicianName,
    Value<String>? routeCode,
    Value<String>? patrolName,
    Value<String?>? initialNote,
    Value<String?>? referenceRouteId,
    Value<String?>? referenceRouteName,
    Value<String>? status,
    Value<int>? gpsIntervalSec,
    Value<double>? gpsDistanceFilterM,
    Value<String>? startedAt,
    Value<String?>? pausedAt,
    Value<String?>? endedAt,
    Value<int>? activeDurationSec,
    Value<double>? totalDistanceM,
    Value<int>? currentSegmentIndex,
    Value<String?>? summaryNote,
    Value<String?>? submittedAt,
    Value<String>? syncStatus,
    Value<String?>? lastSyncError,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return PatrolSessionsCompanion(
      id: id ?? this.id,
      technicianId: technicianId ?? this.technicianId,
      technicianEmail: technicianEmail ?? this.technicianEmail,
      technicianName: technicianName ?? this.technicianName,
      routeCode: routeCode ?? this.routeCode,
      patrolName: patrolName ?? this.patrolName,
      initialNote: initialNote ?? this.initialNote,
      referenceRouteId: referenceRouteId ?? this.referenceRouteId,
      referenceRouteName: referenceRouteName ?? this.referenceRouteName,
      status: status ?? this.status,
      gpsIntervalSec: gpsIntervalSec ?? this.gpsIntervalSec,
      gpsDistanceFilterM: gpsDistanceFilterM ?? this.gpsDistanceFilterM,
      startedAt: startedAt ?? this.startedAt,
      pausedAt: pausedAt ?? this.pausedAt,
      endedAt: endedAt ?? this.endedAt,
      activeDurationSec: activeDurationSec ?? this.activeDurationSec,
      totalDistanceM: totalDistanceM ?? this.totalDistanceM,
      currentSegmentIndex: currentSegmentIndex ?? this.currentSegmentIndex,
      summaryNote: summaryNote ?? this.summaryNote,
      submittedAt: submittedAt ?? this.submittedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncError: lastSyncError ?? this.lastSyncError,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (technicianId.present) {
      map['technician_id'] = Variable<String>(technicianId.value);
    }
    if (technicianEmail.present) {
      map['technician_email'] = Variable<String>(technicianEmail.value);
    }
    if (technicianName.present) {
      map['technician_name'] = Variable<String>(technicianName.value);
    }
    if (routeCode.present) {
      map['route_code'] = Variable<String>(routeCode.value);
    }
    if (patrolName.present) {
      map['patrol_name'] = Variable<String>(patrolName.value);
    }
    if (initialNote.present) {
      map['initial_note'] = Variable<String>(initialNote.value);
    }
    if (referenceRouteId.present) {
      map['reference_route_id'] = Variable<String>(referenceRouteId.value);
    }
    if (referenceRouteName.present) {
      map['reference_route_name'] = Variable<String>(referenceRouteName.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (gpsIntervalSec.present) {
      map['gps_interval_sec'] = Variable<int>(gpsIntervalSec.value);
    }
    if (gpsDistanceFilterM.present) {
      map['gps_distance_filter_m'] = Variable<double>(gpsDistanceFilterM.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<String>(startedAt.value);
    }
    if (pausedAt.present) {
      map['paused_at'] = Variable<String>(pausedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<String>(endedAt.value);
    }
    if (activeDurationSec.present) {
      map['active_duration_sec'] = Variable<int>(activeDurationSec.value);
    }
    if (totalDistanceM.present) {
      map['total_distance_m'] = Variable<double>(totalDistanceM.value);
    }
    if (currentSegmentIndex.present) {
      map['current_segment_index'] = Variable<int>(currentSegmentIndex.value);
    }
    if (summaryNote.present) {
      map['summary_note'] = Variable<String>(summaryNote.value);
    }
    if (submittedAt.present) {
      map['submitted_at'] = Variable<String>(submittedAt.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (lastSyncError.present) {
      map['last_sync_error'] = Variable<String>(lastSyncError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PatrolSessionsCompanion(')
          ..write('id: $id, ')
          ..write('technicianId: $technicianId, ')
          ..write('technicianEmail: $technicianEmail, ')
          ..write('technicianName: $technicianName, ')
          ..write('routeCode: $routeCode, ')
          ..write('patrolName: $patrolName, ')
          ..write('initialNote: $initialNote, ')
          ..write('referenceRouteId: $referenceRouteId, ')
          ..write('referenceRouteName: $referenceRouteName, ')
          ..write('status: $status, ')
          ..write('gpsIntervalSec: $gpsIntervalSec, ')
          ..write('gpsDistanceFilterM: $gpsDistanceFilterM, ')
          ..write('startedAt: $startedAt, ')
          ..write('pausedAt: $pausedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('activeDurationSec: $activeDurationSec, ')
          ..write('totalDistanceM: $totalDistanceM, ')
          ..write('currentSegmentIndex: $currentSegmentIndex, ')
          ..write('summaryNote: $summaryNote, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('lastSyncError: $lastSyncError, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GpsPointsTable extends GpsPoints
    with TableInfo<$GpsPointsTable, GpsPointRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GpsPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _patrolIdMeta = const VerificationMeta(
    'patrolId',
  );
  @override
  late final GeneratedColumn<String> patrolId = GeneratedColumn<String>(
    'patrol_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES patrol_sessions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _sequenceNoMeta = const VerificationMeta(
    'sequenceNo',
  );
  @override
  late final GeneratedColumn<int> sequenceNo = GeneratedColumn<int>(
    'sequence_no',
    aliasedName,
    false,
    check: () => ComparableExpr(sequenceNo).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _segmentIndexMeta = const VerificationMeta(
    'segmentIndex',
  );
  @override
  late final GeneratedColumn<int> segmentIndex = GeneratedColumn<int>(
    'segment_index',
    aliasedName,
    false,
    check: () => ComparableExpr(segmentIndex).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    check: () => ComparableExpr(latitude).isBetweenValues(-90.0, 90.0),
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    check: () => ComparableExpr(longitude).isBetweenValues(-180.0, 180.0),
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _altitudeMeta = const VerificationMeta(
    'altitude',
  );
  @override
  late final GeneratedColumn<double> altitude = GeneratedColumn<double>(
    'altitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _accuracyMeta = const VerificationMeta(
    'accuracy',
  );
  @override
  late final GeneratedColumn<double> accuracy = GeneratedColumn<double>(
    'accuracy',
    aliasedName,
    false,
    check: () => ComparableExpr(accuracy).isBiggerOrEqualValue(0.0),
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _speedMeta = const VerificationMeta('speed');
  @override
  late final GeneratedColumn<double> speed = GeneratedColumn<double>(
    'speed',
    aliasedName,
    false,
    check: () => ComparableExpr(speed).isBiggerOrEqualValue(0.0),
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<String> timestamp = GeneratedColumn<String>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    check: () => syncStatus.isIn(const <String>[
      'pending',
      'syncing',
      'synced',
      'failed',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<String> syncedAt = GeneratedColumn<String>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    patrolId,
    sequenceNo,
    segmentIndex,
    latitude,
    longitude,
    altitude,
    accuracy,
    speed,
    timestamp,
    syncStatus,
    syncedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gps_points';
  @override
  VerificationContext validateIntegrity(
    Insertable<GpsPointRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('patrol_id')) {
      context.handle(
        _patrolIdMeta,
        patrolId.isAcceptableOrUnknown(data['patrol_id']!, _patrolIdMeta),
      );
    } else if (isInserting) {
      context.missing(_patrolIdMeta);
    }
    if (data.containsKey('sequence_no')) {
      context.handle(
        _sequenceNoMeta,
        sequenceNo.isAcceptableOrUnknown(data['sequence_no']!, _sequenceNoMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceNoMeta);
    }
    if (data.containsKey('segment_index')) {
      context.handle(
        _segmentIndexMeta,
        segmentIndex.isAcceptableOrUnknown(
          data['segment_index']!,
          _segmentIndexMeta,
        ),
      );
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('altitude')) {
      context.handle(
        _altitudeMeta,
        altitude.isAcceptableOrUnknown(data['altitude']!, _altitudeMeta),
      );
    }
    if (data.containsKey('accuracy')) {
      context.handle(
        _accuracyMeta,
        accuracy.isAcceptableOrUnknown(data['accuracy']!, _accuracyMeta),
      );
    }
    if (data.containsKey('speed')) {
      context.handle(
        _speedMeta,
        speed.isAcceptableOrUnknown(data['speed']!, _speedMeta),
      );
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GpsPointRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GpsPointRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      patrolId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}patrol_id'],
      )!,
      sequenceNo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence_no'],
      )!,
      segmentIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}segment_index'],
      )!,
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
      altitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude'],
      )!,
      accuracy: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy'],
      )!,
      speed: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}timestamp'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}synced_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $GpsPointsTable createAlias(String alias) {
    return $GpsPointsTable(attachedDatabase, alias);
  }
}

class GpsPointRow extends DataClass implements Insertable<GpsPointRow> {
  final String id;
  final String patrolId;
  final int sequenceNo;
  final int segmentIndex;
  final double latitude;
  final double longitude;
  final double altitude;
  final double accuracy;
  final double speed;
  final String timestamp;
  final String syncStatus;
  final String? syncedAt;
  final String createdAt;
  const GpsPointRow({
    required this.id,
    required this.patrolId,
    required this.sequenceNo,
    required this.segmentIndex,
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.accuracy,
    required this.speed,
    required this.timestamp,
    required this.syncStatus,
    this.syncedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['patrol_id'] = Variable<String>(patrolId);
    map['sequence_no'] = Variable<int>(sequenceNo);
    map['segment_index'] = Variable<int>(segmentIndex);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    map['altitude'] = Variable<double>(altitude);
    map['accuracy'] = Variable<double>(accuracy);
    map['speed'] = Variable<double>(speed);
    map['timestamp'] = Variable<String>(timestamp);
    map['sync_status'] = Variable<String>(syncStatus);
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<String>(syncedAt);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  GpsPointsCompanion toCompanion(bool nullToAbsent) {
    return GpsPointsCompanion(
      id: Value(id),
      patrolId: Value(patrolId),
      sequenceNo: Value(sequenceNo),
      segmentIndex: Value(segmentIndex),
      latitude: Value(latitude),
      longitude: Value(longitude),
      altitude: Value(altitude),
      accuracy: Value(accuracy),
      speed: Value(speed),
      timestamp: Value(timestamp),
      syncStatus: Value(syncStatus),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      createdAt: Value(createdAt),
    );
  }

  factory GpsPointRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GpsPointRow(
      id: serializer.fromJson<String>(json['id']),
      patrolId: serializer.fromJson<String>(json['patrolId']),
      sequenceNo: serializer.fromJson<int>(json['sequenceNo']),
      segmentIndex: serializer.fromJson<int>(json['segmentIndex']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      altitude: serializer.fromJson<double>(json['altitude']),
      accuracy: serializer.fromJson<double>(json['accuracy']),
      speed: serializer.fromJson<double>(json['speed']),
      timestamp: serializer.fromJson<String>(json['timestamp']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      syncedAt: serializer.fromJson<String?>(json['syncedAt']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'patrolId': serializer.toJson<String>(patrolId),
      'sequenceNo': serializer.toJson<int>(sequenceNo),
      'segmentIndex': serializer.toJson<int>(segmentIndex),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'altitude': serializer.toJson<double>(altitude),
      'accuracy': serializer.toJson<double>(accuracy),
      'speed': serializer.toJson<double>(speed),
      'timestamp': serializer.toJson<String>(timestamp),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'syncedAt': serializer.toJson<String?>(syncedAt),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  GpsPointRow copyWith({
    String? id,
    String? patrolId,
    int? sequenceNo,
    int? segmentIndex,
    double? latitude,
    double? longitude,
    double? altitude,
    double? accuracy,
    double? speed,
    String? timestamp,
    String? syncStatus,
    Value<String?> syncedAt = const Value.absent(),
    String? createdAt,
  }) => GpsPointRow(
    id: id ?? this.id,
    patrolId: patrolId ?? this.patrolId,
    sequenceNo: sequenceNo ?? this.sequenceNo,
    segmentIndex: segmentIndex ?? this.segmentIndex,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    altitude: altitude ?? this.altitude,
    accuracy: accuracy ?? this.accuracy,
    speed: speed ?? this.speed,
    timestamp: timestamp ?? this.timestamp,
    syncStatus: syncStatus ?? this.syncStatus,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  GpsPointRow copyWithCompanion(GpsPointsCompanion data) {
    return GpsPointRow(
      id: data.id.present ? data.id.value : this.id,
      patrolId: data.patrolId.present ? data.patrolId.value : this.patrolId,
      sequenceNo: data.sequenceNo.present
          ? data.sequenceNo.value
          : this.sequenceNo,
      segmentIndex: data.segmentIndex.present
          ? data.segmentIndex.value
          : this.segmentIndex,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      altitude: data.altitude.present ? data.altitude.value : this.altitude,
      accuracy: data.accuracy.present ? data.accuracy.value : this.accuracy,
      speed: data.speed.present ? data.speed.value : this.speed,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GpsPointRow(')
          ..write('id: $id, ')
          ..write('patrolId: $patrolId, ')
          ..write('sequenceNo: $sequenceNo, ')
          ..write('segmentIndex: $segmentIndex, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude, ')
          ..write('accuracy: $accuracy, ')
          ..write('speed: $speed, ')
          ..write('timestamp: $timestamp, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    patrolId,
    sequenceNo,
    segmentIndex,
    latitude,
    longitude,
    altitude,
    accuracy,
    speed,
    timestamp,
    syncStatus,
    syncedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GpsPointRow &&
          other.id == this.id &&
          other.patrolId == this.patrolId &&
          other.sequenceNo == this.sequenceNo &&
          other.segmentIndex == this.segmentIndex &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.altitude == this.altitude &&
          other.accuracy == this.accuracy &&
          other.speed == this.speed &&
          other.timestamp == this.timestamp &&
          other.syncStatus == this.syncStatus &&
          other.syncedAt == this.syncedAt &&
          other.createdAt == this.createdAt);
}

class GpsPointsCompanion extends UpdateCompanion<GpsPointRow> {
  final Value<String> id;
  final Value<String> patrolId;
  final Value<int> sequenceNo;
  final Value<int> segmentIndex;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<double> altitude;
  final Value<double> accuracy;
  final Value<double> speed;
  final Value<String> timestamp;
  final Value<String> syncStatus;
  final Value<String?> syncedAt;
  final Value<String> createdAt;
  final Value<int> rowid;
  const GpsPointsCompanion({
    this.id = const Value.absent(),
    this.patrolId = const Value.absent(),
    this.sequenceNo = const Value.absent(),
    this.segmentIndex = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.altitude = const Value.absent(),
    this.accuracy = const Value.absent(),
    this.speed = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GpsPointsCompanion.insert({
    required String id,
    required String patrolId,
    required int sequenceNo,
    this.segmentIndex = const Value.absent(),
    required double latitude,
    required double longitude,
    this.altitude = const Value.absent(),
    this.accuracy = const Value.absent(),
    this.speed = const Value.absent(),
    required String timestamp,
    this.syncStatus = const Value.absent(),
    this.syncedAt = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       patrolId = Value(patrolId),
       sequenceNo = Value(sequenceNo),
       latitude = Value(latitude),
       longitude = Value(longitude),
       timestamp = Value(timestamp),
       createdAt = Value(createdAt);
  static Insertable<GpsPointRow> custom({
    Expression<String>? id,
    Expression<String>? patrolId,
    Expression<int>? sequenceNo,
    Expression<int>? segmentIndex,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<double>? altitude,
    Expression<double>? accuracy,
    Expression<double>? speed,
    Expression<String>? timestamp,
    Expression<String>? syncStatus,
    Expression<String>? syncedAt,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (patrolId != null) 'patrol_id': patrolId,
      if (sequenceNo != null) 'sequence_no': sequenceNo,
      if (segmentIndex != null) 'segment_index': segmentIndex,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (altitude != null) 'altitude': altitude,
      if (accuracy != null) 'accuracy': accuracy,
      if (speed != null) 'speed': speed,
      if (timestamp != null) 'timestamp': timestamp,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GpsPointsCompanion copyWith({
    Value<String>? id,
    Value<String>? patrolId,
    Value<int>? sequenceNo,
    Value<int>? segmentIndex,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<double>? altitude,
    Value<double>? accuracy,
    Value<double>? speed,
    Value<String>? timestamp,
    Value<String>? syncStatus,
    Value<String?>? syncedAt,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return GpsPointsCompanion(
      id: id ?? this.id,
      patrolId: patrolId ?? this.patrolId,
      sequenceNo: sequenceNo ?? this.sequenceNo,
      segmentIndex: segmentIndex ?? this.segmentIndex,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitude: altitude ?? this.altitude,
      accuracy: accuracy ?? this.accuracy,
      speed: speed ?? this.speed,
      timestamp: timestamp ?? this.timestamp,
      syncStatus: syncStatus ?? this.syncStatus,
      syncedAt: syncedAt ?? this.syncedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (patrolId.present) {
      map['patrol_id'] = Variable<String>(patrolId.value);
    }
    if (sequenceNo.present) {
      map['sequence_no'] = Variable<int>(sequenceNo.value);
    }
    if (segmentIndex.present) {
      map['segment_index'] = Variable<int>(segmentIndex.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (altitude.present) {
      map['altitude'] = Variable<double>(altitude.value);
    }
    if (accuracy.present) {
      map['accuracy'] = Variable<double>(accuracy.value);
    }
    if (speed.present) {
      map['speed'] = Variable<double>(speed.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<String>(timestamp.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<String>(syncedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GpsPointsCompanion(')
          ..write('id: $id, ')
          ..write('patrolId: $patrolId, ')
          ..write('sequenceNo: $sequenceNo, ')
          ..write('segmentIndex: $segmentIndex, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude, ')
          ..write('accuracy: $accuracy, ')
          ..write('speed: $speed, ')
          ..write('timestamp: $timestamp, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PatrolPhotosTable extends PatrolPhotos
    with TableInfo<$PatrolPhotosTable, PatrolPhotoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PatrolPhotosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _patrolIdMeta = const VerificationMeta(
    'patrolId',
  );
  @override
  late final GeneratedColumn<String> patrolId = GeneratedColumn<String>(
    'patrol_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES patrol_sessions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _localFilePathMeta = const VerificationMeta(
    'localFilePath',
  );
  @override
  late final GeneratedColumn<String> localFilePath = GeneratedColumn<String>(
    'local_file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localFileDeletedMeta = const VerificationMeta(
    'localFileDeleted',
  );
  @override
  late final GeneratedColumn<int> localFileDeleted = GeneratedColumn<int>(
    'local_file_deleted',
    aliasedName,
    false,
    check: () => localFileDeleted.isIn(const <int>[0, 1]),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileSizeBytesMeta = const VerificationMeta(
    'fileSizeBytes',
  );
  @override
  late final GeneratedColumn<int> fileSizeBytes = GeneratedColumn<int>(
    'file_size_bytes',
    aliasedName,
    false,
    check: () => ComparableExpr(fileSizeBytes).isBiggerThanValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileSha256Meta = const VerificationMeta(
    'fileSha256',
  );
  @override
  late final GeneratedColumn<String> fileSha256 = GeneratedColumn<String>(
    'file_sha256',
    aliasedName,
    false,
    check: () => fileSha256.length.equals(64),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remoteStoragePathMeta = const VerificationMeta(
    'remoteStoragePath',
  );
  @override
  late final GeneratedColumn<String> remoteStoragePath =
      GeneratedColumn<String>(
        'remote_storage_path',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    check: () => ComparableExpr(latitude).isBetweenValues(-90.0, 90.0),
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    check: () => ComparableExpr(longitude).isBetweenValues(-180.0, 180.0),
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _altitudeMeta = const VerificationMeta(
    'altitude',
  );
  @override
  late final GeneratedColumn<double> altitude = GeneratedColumn<double>(
    'altitude',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _capturedAtMeta = const VerificationMeta(
    'capturedAt',
  );
  @override
  late final GeneratedColumn<String> capturedAt = GeneratedColumn<String>(
    'captured_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _watermarkTextMeta = const VerificationMeta(
    'watermarkText',
  );
  @override
  late final GeneratedColumn<String> watermarkText = GeneratedColumn<String>(
    'watermark_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exifWrittenMeta = const VerificationMeta(
    'exifWritten',
  );
  @override
  late final GeneratedColumn<int> exifWritten = GeneratedColumn<int>(
    'exif_written',
    aliasedName,
    false,
    check: () => exifWritten.isIn(const <int>[0, 1]),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    check: () => syncStatus.isIn(const <String>[
      'pending',
      'syncing',
      'synced',
      'failed',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _lastSyncErrorMeta = const VerificationMeta(
    'lastSyncError',
  );
  @override
  late final GeneratedColumn<String> lastSyncError = GeneratedColumn<String>(
    'last_sync_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<String> syncedAt = GeneratedColumn<String>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    patrolId,
    localFilePath,
    localFileDeleted,
    fileName,
    fileSizeBytes,
    fileSha256,
    remoteStoragePath,
    latitude,
    longitude,
    altitude,
    capturedAt,
    watermarkText,
    exifWritten,
    note,
    syncStatus,
    lastSyncError,
    syncedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'patrol_photos';
  @override
  VerificationContext validateIntegrity(
    Insertable<PatrolPhotoRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('patrol_id')) {
      context.handle(
        _patrolIdMeta,
        patrolId.isAcceptableOrUnknown(data['patrol_id']!, _patrolIdMeta),
      );
    } else if (isInserting) {
      context.missing(_patrolIdMeta);
    }
    if (data.containsKey('local_file_path')) {
      context.handle(
        _localFilePathMeta,
        localFilePath.isAcceptableOrUnknown(
          data['local_file_path']!,
          _localFilePathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_localFilePathMeta);
    }
    if (data.containsKey('local_file_deleted')) {
      context.handle(
        _localFileDeletedMeta,
        localFileDeleted.isAcceptableOrUnknown(
          data['local_file_deleted']!,
          _localFileDeletedMeta,
        ),
      );
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('file_size_bytes')) {
      context.handle(
        _fileSizeBytesMeta,
        fileSizeBytes.isAcceptableOrUnknown(
          data['file_size_bytes']!,
          _fileSizeBytesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fileSizeBytesMeta);
    }
    if (data.containsKey('file_sha256')) {
      context.handle(
        _fileSha256Meta,
        fileSha256.isAcceptableOrUnknown(data['file_sha256']!, _fileSha256Meta),
      );
    } else if (isInserting) {
      context.missing(_fileSha256Meta);
    }
    if (data.containsKey('remote_storage_path')) {
      context.handle(
        _remoteStoragePathMeta,
        remoteStoragePath.isAcceptableOrUnknown(
          data['remote_storage_path']!,
          _remoteStoragePathMeta,
        ),
      );
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('altitude')) {
      context.handle(
        _altitudeMeta,
        altitude.isAcceptableOrUnknown(data['altitude']!, _altitudeMeta),
      );
    }
    if (data.containsKey('captured_at')) {
      context.handle(
        _capturedAtMeta,
        capturedAt.isAcceptableOrUnknown(data['captured_at']!, _capturedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_capturedAtMeta);
    }
    if (data.containsKey('watermark_text')) {
      context.handle(
        _watermarkTextMeta,
        watermarkText.isAcceptableOrUnknown(
          data['watermark_text']!,
          _watermarkTextMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_watermarkTextMeta);
    }
    if (data.containsKey('exif_written')) {
      context.handle(
        _exifWrittenMeta,
        exifWritten.isAcceptableOrUnknown(
          data['exif_written']!,
          _exifWrittenMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('last_sync_error')) {
      context.handle(
        _lastSyncErrorMeta,
        lastSyncError.isAcceptableOrUnknown(
          data['last_sync_error']!,
          _lastSyncErrorMeta,
        ),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PatrolPhotoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PatrolPhotoRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      patrolId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}patrol_id'],
      )!,
      localFilePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_file_path'],
      )!,
      localFileDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_file_deleted'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      fileSizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_size_bytes'],
      )!,
      fileSha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_sha256'],
      )!,
      remoteStoragePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_storage_path'],
      ),
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
      altitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude'],
      ),
      capturedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}captured_at'],
      )!,
      watermarkText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}watermark_text'],
      )!,
      exifWritten: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}exif_written'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      lastSyncError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_sync_error'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}synced_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PatrolPhotosTable createAlias(String alias) {
    return $PatrolPhotosTable(attachedDatabase, alias);
  }
}

class PatrolPhotoRow extends DataClass implements Insertable<PatrolPhotoRow> {
  final String id;
  final String patrolId;
  final String localFilePath;
  final int localFileDeleted;
  final String fileName;
  final int fileSizeBytes;
  final String fileSha256;
  final String? remoteStoragePath;
  final double latitude;
  final double longitude;
  final double? altitude;
  final String capturedAt;
  final String watermarkText;
  final int exifWritten;
  final String? note;
  final String syncStatus;
  final String? lastSyncError;
  final String? syncedAt;
  final String createdAt;
  const PatrolPhotoRow({
    required this.id,
    required this.patrolId,
    required this.localFilePath,
    required this.localFileDeleted,
    required this.fileName,
    required this.fileSizeBytes,
    required this.fileSha256,
    this.remoteStoragePath,
    required this.latitude,
    required this.longitude,
    this.altitude,
    required this.capturedAt,
    required this.watermarkText,
    required this.exifWritten,
    this.note,
    required this.syncStatus,
    this.lastSyncError,
    this.syncedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['patrol_id'] = Variable<String>(patrolId);
    map['local_file_path'] = Variable<String>(localFilePath);
    map['local_file_deleted'] = Variable<int>(localFileDeleted);
    map['file_name'] = Variable<String>(fileName);
    map['file_size_bytes'] = Variable<int>(fileSizeBytes);
    map['file_sha256'] = Variable<String>(fileSha256);
    if (!nullToAbsent || remoteStoragePath != null) {
      map['remote_storage_path'] = Variable<String>(remoteStoragePath);
    }
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    if (!nullToAbsent || altitude != null) {
      map['altitude'] = Variable<double>(altitude);
    }
    map['captured_at'] = Variable<String>(capturedAt);
    map['watermark_text'] = Variable<String>(watermarkText);
    map['exif_written'] = Variable<int>(exifWritten);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    if (!nullToAbsent || lastSyncError != null) {
      map['last_sync_error'] = Variable<String>(lastSyncError);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<String>(syncedAt);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  PatrolPhotosCompanion toCompanion(bool nullToAbsent) {
    return PatrolPhotosCompanion(
      id: Value(id),
      patrolId: Value(patrolId),
      localFilePath: Value(localFilePath),
      localFileDeleted: Value(localFileDeleted),
      fileName: Value(fileName),
      fileSizeBytes: Value(fileSizeBytes),
      fileSha256: Value(fileSha256),
      remoteStoragePath: remoteStoragePath == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteStoragePath),
      latitude: Value(latitude),
      longitude: Value(longitude),
      altitude: altitude == null && nullToAbsent
          ? const Value.absent()
          : Value(altitude),
      capturedAt: Value(capturedAt),
      watermarkText: Value(watermarkText),
      exifWritten: Value(exifWritten),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      syncStatus: Value(syncStatus),
      lastSyncError: lastSyncError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncError),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      createdAt: Value(createdAt),
    );
  }

  factory PatrolPhotoRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PatrolPhotoRow(
      id: serializer.fromJson<String>(json['id']),
      patrolId: serializer.fromJson<String>(json['patrolId']),
      localFilePath: serializer.fromJson<String>(json['localFilePath']),
      localFileDeleted: serializer.fromJson<int>(json['localFileDeleted']),
      fileName: serializer.fromJson<String>(json['fileName']),
      fileSizeBytes: serializer.fromJson<int>(json['fileSizeBytes']),
      fileSha256: serializer.fromJson<String>(json['fileSha256']),
      remoteStoragePath: serializer.fromJson<String?>(
        json['remoteStoragePath'],
      ),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      altitude: serializer.fromJson<double?>(json['altitude']),
      capturedAt: serializer.fromJson<String>(json['capturedAt']),
      watermarkText: serializer.fromJson<String>(json['watermarkText']),
      exifWritten: serializer.fromJson<int>(json['exifWritten']),
      note: serializer.fromJson<String?>(json['note']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      lastSyncError: serializer.fromJson<String?>(json['lastSyncError']),
      syncedAt: serializer.fromJson<String?>(json['syncedAt']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'patrolId': serializer.toJson<String>(patrolId),
      'localFilePath': serializer.toJson<String>(localFilePath),
      'localFileDeleted': serializer.toJson<int>(localFileDeleted),
      'fileName': serializer.toJson<String>(fileName),
      'fileSizeBytes': serializer.toJson<int>(fileSizeBytes),
      'fileSha256': serializer.toJson<String>(fileSha256),
      'remoteStoragePath': serializer.toJson<String?>(remoteStoragePath),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'altitude': serializer.toJson<double?>(altitude),
      'capturedAt': serializer.toJson<String>(capturedAt),
      'watermarkText': serializer.toJson<String>(watermarkText),
      'exifWritten': serializer.toJson<int>(exifWritten),
      'note': serializer.toJson<String?>(note),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'lastSyncError': serializer.toJson<String?>(lastSyncError),
      'syncedAt': serializer.toJson<String?>(syncedAt),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  PatrolPhotoRow copyWith({
    String? id,
    String? patrolId,
    String? localFilePath,
    int? localFileDeleted,
    String? fileName,
    int? fileSizeBytes,
    String? fileSha256,
    Value<String?> remoteStoragePath = const Value.absent(),
    double? latitude,
    double? longitude,
    Value<double?> altitude = const Value.absent(),
    String? capturedAt,
    String? watermarkText,
    int? exifWritten,
    Value<String?> note = const Value.absent(),
    String? syncStatus,
    Value<String?> lastSyncError = const Value.absent(),
    Value<String?> syncedAt = const Value.absent(),
    String? createdAt,
  }) => PatrolPhotoRow(
    id: id ?? this.id,
    patrolId: patrolId ?? this.patrolId,
    localFilePath: localFilePath ?? this.localFilePath,
    localFileDeleted: localFileDeleted ?? this.localFileDeleted,
    fileName: fileName ?? this.fileName,
    fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
    fileSha256: fileSha256 ?? this.fileSha256,
    remoteStoragePath: remoteStoragePath.present
        ? remoteStoragePath.value
        : this.remoteStoragePath,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    altitude: altitude.present ? altitude.value : this.altitude,
    capturedAt: capturedAt ?? this.capturedAt,
    watermarkText: watermarkText ?? this.watermarkText,
    exifWritten: exifWritten ?? this.exifWritten,
    note: note.present ? note.value : this.note,
    syncStatus: syncStatus ?? this.syncStatus,
    lastSyncError: lastSyncError.present
        ? lastSyncError.value
        : this.lastSyncError,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  PatrolPhotoRow copyWithCompanion(PatrolPhotosCompanion data) {
    return PatrolPhotoRow(
      id: data.id.present ? data.id.value : this.id,
      patrolId: data.patrolId.present ? data.patrolId.value : this.patrolId,
      localFilePath: data.localFilePath.present
          ? data.localFilePath.value
          : this.localFilePath,
      localFileDeleted: data.localFileDeleted.present
          ? data.localFileDeleted.value
          : this.localFileDeleted,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      fileSizeBytes: data.fileSizeBytes.present
          ? data.fileSizeBytes.value
          : this.fileSizeBytes,
      fileSha256: data.fileSha256.present
          ? data.fileSha256.value
          : this.fileSha256,
      remoteStoragePath: data.remoteStoragePath.present
          ? data.remoteStoragePath.value
          : this.remoteStoragePath,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      altitude: data.altitude.present ? data.altitude.value : this.altitude,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
      watermarkText: data.watermarkText.present
          ? data.watermarkText.value
          : this.watermarkText,
      exifWritten: data.exifWritten.present
          ? data.exifWritten.value
          : this.exifWritten,
      note: data.note.present ? data.note.value : this.note,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      lastSyncError: data.lastSyncError.present
          ? data.lastSyncError.value
          : this.lastSyncError,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PatrolPhotoRow(')
          ..write('id: $id, ')
          ..write('patrolId: $patrolId, ')
          ..write('localFilePath: $localFilePath, ')
          ..write('localFileDeleted: $localFileDeleted, ')
          ..write('fileName: $fileName, ')
          ..write('fileSizeBytes: $fileSizeBytes, ')
          ..write('fileSha256: $fileSha256, ')
          ..write('remoteStoragePath: $remoteStoragePath, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('watermarkText: $watermarkText, ')
          ..write('exifWritten: $exifWritten, ')
          ..write('note: $note, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('lastSyncError: $lastSyncError, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    patrolId,
    localFilePath,
    localFileDeleted,
    fileName,
    fileSizeBytes,
    fileSha256,
    remoteStoragePath,
    latitude,
    longitude,
    altitude,
    capturedAt,
    watermarkText,
    exifWritten,
    note,
    syncStatus,
    lastSyncError,
    syncedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PatrolPhotoRow &&
          other.id == this.id &&
          other.patrolId == this.patrolId &&
          other.localFilePath == this.localFilePath &&
          other.localFileDeleted == this.localFileDeleted &&
          other.fileName == this.fileName &&
          other.fileSizeBytes == this.fileSizeBytes &&
          other.fileSha256 == this.fileSha256 &&
          other.remoteStoragePath == this.remoteStoragePath &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.altitude == this.altitude &&
          other.capturedAt == this.capturedAt &&
          other.watermarkText == this.watermarkText &&
          other.exifWritten == this.exifWritten &&
          other.note == this.note &&
          other.syncStatus == this.syncStatus &&
          other.lastSyncError == this.lastSyncError &&
          other.syncedAt == this.syncedAt &&
          other.createdAt == this.createdAt);
}

class PatrolPhotosCompanion extends UpdateCompanion<PatrolPhotoRow> {
  final Value<String> id;
  final Value<String> patrolId;
  final Value<String> localFilePath;
  final Value<int> localFileDeleted;
  final Value<String> fileName;
  final Value<int> fileSizeBytes;
  final Value<String> fileSha256;
  final Value<String?> remoteStoragePath;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<double?> altitude;
  final Value<String> capturedAt;
  final Value<String> watermarkText;
  final Value<int> exifWritten;
  final Value<String?> note;
  final Value<String> syncStatus;
  final Value<String?> lastSyncError;
  final Value<String?> syncedAt;
  final Value<String> createdAt;
  final Value<int> rowid;
  const PatrolPhotosCompanion({
    this.id = const Value.absent(),
    this.patrolId = const Value.absent(),
    this.localFilePath = const Value.absent(),
    this.localFileDeleted = const Value.absent(),
    this.fileName = const Value.absent(),
    this.fileSizeBytes = const Value.absent(),
    this.fileSha256 = const Value.absent(),
    this.remoteStoragePath = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.altitude = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.watermarkText = const Value.absent(),
    this.exifWritten = const Value.absent(),
    this.note = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.lastSyncError = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PatrolPhotosCompanion.insert({
    required String id,
    required String patrolId,
    required String localFilePath,
    this.localFileDeleted = const Value.absent(),
    required String fileName,
    required int fileSizeBytes,
    required String fileSha256,
    this.remoteStoragePath = const Value.absent(),
    required double latitude,
    required double longitude,
    this.altitude = const Value.absent(),
    required String capturedAt,
    required String watermarkText,
    this.exifWritten = const Value.absent(),
    this.note = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.lastSyncError = const Value.absent(),
    this.syncedAt = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       patrolId = Value(patrolId),
       localFilePath = Value(localFilePath),
       fileName = Value(fileName),
       fileSizeBytes = Value(fileSizeBytes),
       fileSha256 = Value(fileSha256),
       latitude = Value(latitude),
       longitude = Value(longitude),
       capturedAt = Value(capturedAt),
       watermarkText = Value(watermarkText),
       createdAt = Value(createdAt);
  static Insertable<PatrolPhotoRow> custom({
    Expression<String>? id,
    Expression<String>? patrolId,
    Expression<String>? localFilePath,
    Expression<int>? localFileDeleted,
    Expression<String>? fileName,
    Expression<int>? fileSizeBytes,
    Expression<String>? fileSha256,
    Expression<String>? remoteStoragePath,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<double>? altitude,
    Expression<String>? capturedAt,
    Expression<String>? watermarkText,
    Expression<int>? exifWritten,
    Expression<String>? note,
    Expression<String>? syncStatus,
    Expression<String>? lastSyncError,
    Expression<String>? syncedAt,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (patrolId != null) 'patrol_id': patrolId,
      if (localFilePath != null) 'local_file_path': localFilePath,
      if (localFileDeleted != null) 'local_file_deleted': localFileDeleted,
      if (fileName != null) 'file_name': fileName,
      if (fileSizeBytes != null) 'file_size_bytes': fileSizeBytes,
      if (fileSha256 != null) 'file_sha256': fileSha256,
      if (remoteStoragePath != null) 'remote_storage_path': remoteStoragePath,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (altitude != null) 'altitude': altitude,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (watermarkText != null) 'watermark_text': watermarkText,
      if (exifWritten != null) 'exif_written': exifWritten,
      if (note != null) 'note': note,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (lastSyncError != null) 'last_sync_error': lastSyncError,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PatrolPhotosCompanion copyWith({
    Value<String>? id,
    Value<String>? patrolId,
    Value<String>? localFilePath,
    Value<int>? localFileDeleted,
    Value<String>? fileName,
    Value<int>? fileSizeBytes,
    Value<String>? fileSha256,
    Value<String?>? remoteStoragePath,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<double?>? altitude,
    Value<String>? capturedAt,
    Value<String>? watermarkText,
    Value<int>? exifWritten,
    Value<String?>? note,
    Value<String>? syncStatus,
    Value<String?>? lastSyncError,
    Value<String?>? syncedAt,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return PatrolPhotosCompanion(
      id: id ?? this.id,
      patrolId: patrolId ?? this.patrolId,
      localFilePath: localFilePath ?? this.localFilePath,
      localFileDeleted: localFileDeleted ?? this.localFileDeleted,
      fileName: fileName ?? this.fileName,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      fileSha256: fileSha256 ?? this.fileSha256,
      remoteStoragePath: remoteStoragePath ?? this.remoteStoragePath,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitude: altitude ?? this.altitude,
      capturedAt: capturedAt ?? this.capturedAt,
      watermarkText: watermarkText ?? this.watermarkText,
      exifWritten: exifWritten ?? this.exifWritten,
      note: note ?? this.note,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncError: lastSyncError ?? this.lastSyncError,
      syncedAt: syncedAt ?? this.syncedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (patrolId.present) {
      map['patrol_id'] = Variable<String>(patrolId.value);
    }
    if (localFilePath.present) {
      map['local_file_path'] = Variable<String>(localFilePath.value);
    }
    if (localFileDeleted.present) {
      map['local_file_deleted'] = Variable<int>(localFileDeleted.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (fileSizeBytes.present) {
      map['file_size_bytes'] = Variable<int>(fileSizeBytes.value);
    }
    if (fileSha256.present) {
      map['file_sha256'] = Variable<String>(fileSha256.value);
    }
    if (remoteStoragePath.present) {
      map['remote_storage_path'] = Variable<String>(remoteStoragePath.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (altitude.present) {
      map['altitude'] = Variable<double>(altitude.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<String>(capturedAt.value);
    }
    if (watermarkText.present) {
      map['watermark_text'] = Variable<String>(watermarkText.value);
    }
    if (exifWritten.present) {
      map['exif_written'] = Variable<int>(exifWritten.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (lastSyncError.present) {
      map['last_sync_error'] = Variable<String>(lastSyncError.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<String>(syncedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PatrolPhotosCompanion(')
          ..write('id: $id, ')
          ..write('patrolId: $patrolId, ')
          ..write('localFilePath: $localFilePath, ')
          ..write('localFileDeleted: $localFileDeleted, ')
          ..write('fileName: $fileName, ')
          ..write('fileSizeBytes: $fileSizeBytes, ')
          ..write('fileSha256: $fileSha256, ')
          ..write('remoteStoragePath: $remoteStoragePath, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('watermarkText: $watermarkText, ')
          ..write('exifWritten: $exifWritten, ')
          ..write('note: $note, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('lastSyncError: $lastSyncError, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PatrolReportsTable extends PatrolReports
    with TableInfo<$PatrolReportsTable, PatrolReportRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PatrolReportsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _patrolIdMeta = const VerificationMeta(
    'patrolId',
  );
  @override
  late final GeneratedColumn<String> patrolId = GeneratedColumn<String>(
    'patrol_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'UNIQUE REFERENCES patrol_sessions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _technicianIdMeta = const VerificationMeta(
    'technicianId',
  );
  @override
  late final GeneratedColumn<String> technicianId = GeneratedColumn<String>(
    'technician_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _technicianEmailMeta = const VerificationMeta(
    'technicianEmail',
  );
  @override
  late final GeneratedColumn<String> technicianEmail = GeneratedColumn<String>(
    'technician_email',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _technicianNameMeta = const VerificationMeta(
    'technicianName',
  );
  @override
  late final GeneratedColumn<String> technicianName = GeneratedColumn<String>(
    'technician_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routeCodeMeta = const VerificationMeta(
    'routeCode',
  );
  @override
  late final GeneratedColumn<String> routeCode = GeneratedColumn<String>(
    'route_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _patrolNameMeta = const VerificationMeta(
    'patrolName',
  );
  @override
  late final GeneratedColumn<String> patrolName = GeneratedColumn<String>(
    'patrol_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _initialNoteMeta = const VerificationMeta(
    'initialNote',
  );
  @override
  late final GeneratedColumn<String> initialNote = GeneratedColumn<String>(
    'initial_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _referenceRouteNameMeta =
      const VerificationMeta('referenceRouteName');
  @override
  late final GeneratedColumn<String> referenceRouteName =
      GeneratedColumn<String>(
        'reference_route_name',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<String> startedAt = GeneratedColumn<String>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<String> endedAt = GeneratedColumn<String>(
    'ended_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activeDurationSecMeta = const VerificationMeta(
    'activeDurationSec',
  );
  @override
  late final GeneratedColumn<int> activeDurationSec = GeneratedColumn<int>(
    'active_duration_sec',
    aliasedName,
    false,
    check: () => ComparableExpr(activeDurationSec).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalDistanceMMeta = const VerificationMeta(
    'totalDistanceM',
  );
  @override
  late final GeneratedColumn<double> totalDistanceM = GeneratedColumn<double>(
    'total_distance_m',
    aliasedName,
    false,
    check: () => ComparableExpr(totalDistanceM).isBiggerOrEqualValue(0.0),
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _gpsPointCountMeta = const VerificationMeta(
    'gpsPointCount',
  );
  @override
  late final GeneratedColumn<int> gpsPointCount = GeneratedColumn<int>(
    'gps_point_count',
    aliasedName,
    false,
    check: () => ComparableExpr(gpsPointCount).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _photoCountMeta = const VerificationMeta(
    'photoCount',
  );
  @override
  late final GeneratedColumn<int> photoCount = GeneratedColumn<int>(
    'photo_count',
    aliasedName,
    false,
    check: () => ComparableExpr(photoCount).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _summaryNoteMeta = const VerificationMeta(
    'summaryNote',
  );
  @override
  late final GeneratedColumn<String> summaryNote = GeneratedColumn<String>(
    'summary_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _submittedAtMeta = const VerificationMeta(
    'submittedAt',
  );
  @override
  late final GeneratedColumn<String> submittedAt = GeneratedColumn<String>(
    'submitted_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverReportCodeMeta = const VerificationMeta(
    'serverReportCode',
  );
  @override
  late final GeneratedColumn<String> serverReportCode = GeneratedColumn<String>(
    'server_report_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    check: () => syncStatus.isIn(const <String>[
      'pending',
      'syncing',
      'synced',
      'failed',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _lastSyncErrorMeta = const VerificationMeta(
    'lastSyncError',
  );
  @override
  late final GeneratedColumn<String> lastSyncError = GeneratedColumn<String>(
    'last_sync_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<String> syncedAt = GeneratedColumn<String>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    patrolId,
    technicianId,
    technicianEmail,
    technicianName,
    routeCode,
    patrolName,
    initialNote,
    referenceRouteName,
    startedAt,
    endedAt,
    activeDurationSec,
    totalDistanceM,
    gpsPointCount,
    photoCount,
    summaryNote,
    submittedAt,
    serverReportCode,
    syncStatus,
    lastSyncError,
    syncedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'patrol_reports';
  @override
  VerificationContext validateIntegrity(
    Insertable<PatrolReportRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('patrol_id')) {
      context.handle(
        _patrolIdMeta,
        patrolId.isAcceptableOrUnknown(data['patrol_id']!, _patrolIdMeta),
      );
    } else if (isInserting) {
      context.missing(_patrolIdMeta);
    }
    if (data.containsKey('technician_id')) {
      context.handle(
        _technicianIdMeta,
        technicianId.isAcceptableOrUnknown(
          data['technician_id']!,
          _technicianIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianIdMeta);
    }
    if (data.containsKey('technician_email')) {
      context.handle(
        _technicianEmailMeta,
        technicianEmail.isAcceptableOrUnknown(
          data['technician_email']!,
          _technicianEmailMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianEmailMeta);
    }
    if (data.containsKey('technician_name')) {
      context.handle(
        _technicianNameMeta,
        technicianName.isAcceptableOrUnknown(
          data['technician_name']!,
          _technicianNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_technicianNameMeta);
    }
    if (data.containsKey('route_code')) {
      context.handle(
        _routeCodeMeta,
        routeCode.isAcceptableOrUnknown(data['route_code']!, _routeCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_routeCodeMeta);
    }
    if (data.containsKey('patrol_name')) {
      context.handle(
        _patrolNameMeta,
        patrolName.isAcceptableOrUnknown(data['patrol_name']!, _patrolNameMeta),
      );
    } else if (isInserting) {
      context.missing(_patrolNameMeta);
    }
    if (data.containsKey('initial_note')) {
      context.handle(
        _initialNoteMeta,
        initialNote.isAcceptableOrUnknown(
          data['initial_note']!,
          _initialNoteMeta,
        ),
      );
    }
    if (data.containsKey('reference_route_name')) {
      context.handle(
        _referenceRouteNameMeta,
        referenceRouteName.isAcceptableOrUnknown(
          data['reference_route_name']!,
          _referenceRouteNameMeta,
        ),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_endedAtMeta);
    }
    if (data.containsKey('active_duration_sec')) {
      context.handle(
        _activeDurationSecMeta,
        activeDurationSec.isAcceptableOrUnknown(
          data['active_duration_sec']!,
          _activeDurationSecMeta,
        ),
      );
    }
    if (data.containsKey('total_distance_m')) {
      context.handle(
        _totalDistanceMMeta,
        totalDistanceM.isAcceptableOrUnknown(
          data['total_distance_m']!,
          _totalDistanceMMeta,
        ),
      );
    }
    if (data.containsKey('gps_point_count')) {
      context.handle(
        _gpsPointCountMeta,
        gpsPointCount.isAcceptableOrUnknown(
          data['gps_point_count']!,
          _gpsPointCountMeta,
        ),
      );
    }
    if (data.containsKey('photo_count')) {
      context.handle(
        _photoCountMeta,
        photoCount.isAcceptableOrUnknown(data['photo_count']!, _photoCountMeta),
      );
    }
    if (data.containsKey('summary_note')) {
      context.handle(
        _summaryNoteMeta,
        summaryNote.isAcceptableOrUnknown(
          data['summary_note']!,
          _summaryNoteMeta,
        ),
      );
    }
    if (data.containsKey('submitted_at')) {
      context.handle(
        _submittedAtMeta,
        submittedAt.isAcceptableOrUnknown(
          data['submitted_at']!,
          _submittedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_submittedAtMeta);
    }
    if (data.containsKey('server_report_code')) {
      context.handle(
        _serverReportCodeMeta,
        serverReportCode.isAcceptableOrUnknown(
          data['server_report_code']!,
          _serverReportCodeMeta,
        ),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('last_sync_error')) {
      context.handle(
        _lastSyncErrorMeta,
        lastSyncError.isAcceptableOrUnknown(
          data['last_sync_error']!,
          _lastSyncErrorMeta,
        ),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PatrolReportRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PatrolReportRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      patrolId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}patrol_id'],
      )!,
      technicianId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_id'],
      )!,
      technicianEmail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_email'],
      )!,
      technicianName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technician_name'],
      )!,
      routeCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route_code'],
      )!,
      patrolName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}patrol_name'],
      )!,
      initialNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}initial_note'],
      ),
      referenceRouteName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reference_route_name'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ended_at'],
      )!,
      activeDurationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_duration_sec'],
      )!,
      totalDistanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_distance_m'],
      )!,
      gpsPointCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}gps_point_count'],
      )!,
      photoCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}photo_count'],
      )!,
      summaryNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_note'],
      ),
      submittedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}submitted_at'],
      )!,
      serverReportCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_report_code'],
      ),
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      lastSyncError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_sync_error'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}synced_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PatrolReportsTable createAlias(String alias) {
    return $PatrolReportsTable(attachedDatabase, alias);
  }
}

class PatrolReportRow extends DataClass implements Insertable<PatrolReportRow> {
  final String id;
  final String patrolId;
  final String technicianId;
  final String technicianEmail;
  final String technicianName;
  final String routeCode;
  final String patrolName;
  final String? initialNote;
  final String? referenceRouteName;
  final String startedAt;
  final String endedAt;
  final int activeDurationSec;
  final double totalDistanceM;
  final int gpsPointCount;
  final int photoCount;
  final String? summaryNote;
  final String submittedAt;
  final String? serverReportCode;
  final String syncStatus;
  final String? lastSyncError;
  final String? syncedAt;
  final String createdAt;
  const PatrolReportRow({
    required this.id,
    required this.patrolId,
    required this.technicianId,
    required this.technicianEmail,
    required this.technicianName,
    required this.routeCode,
    required this.patrolName,
    this.initialNote,
    this.referenceRouteName,
    required this.startedAt,
    required this.endedAt,
    required this.activeDurationSec,
    required this.totalDistanceM,
    required this.gpsPointCount,
    required this.photoCount,
    this.summaryNote,
    required this.submittedAt,
    this.serverReportCode,
    required this.syncStatus,
    this.lastSyncError,
    this.syncedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['patrol_id'] = Variable<String>(patrolId);
    map['technician_id'] = Variable<String>(technicianId);
    map['technician_email'] = Variable<String>(technicianEmail);
    map['technician_name'] = Variable<String>(technicianName);
    map['route_code'] = Variable<String>(routeCode);
    map['patrol_name'] = Variable<String>(patrolName);
    if (!nullToAbsent || initialNote != null) {
      map['initial_note'] = Variable<String>(initialNote);
    }
    if (!nullToAbsent || referenceRouteName != null) {
      map['reference_route_name'] = Variable<String>(referenceRouteName);
    }
    map['started_at'] = Variable<String>(startedAt);
    map['ended_at'] = Variable<String>(endedAt);
    map['active_duration_sec'] = Variable<int>(activeDurationSec);
    map['total_distance_m'] = Variable<double>(totalDistanceM);
    map['gps_point_count'] = Variable<int>(gpsPointCount);
    map['photo_count'] = Variable<int>(photoCount);
    if (!nullToAbsent || summaryNote != null) {
      map['summary_note'] = Variable<String>(summaryNote);
    }
    map['submitted_at'] = Variable<String>(submittedAt);
    if (!nullToAbsent || serverReportCode != null) {
      map['server_report_code'] = Variable<String>(serverReportCode);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    if (!nullToAbsent || lastSyncError != null) {
      map['last_sync_error'] = Variable<String>(lastSyncError);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<String>(syncedAt);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  PatrolReportsCompanion toCompanion(bool nullToAbsent) {
    return PatrolReportsCompanion(
      id: Value(id),
      patrolId: Value(patrolId),
      technicianId: Value(technicianId),
      technicianEmail: Value(technicianEmail),
      technicianName: Value(technicianName),
      routeCode: Value(routeCode),
      patrolName: Value(patrolName),
      initialNote: initialNote == null && nullToAbsent
          ? const Value.absent()
          : Value(initialNote),
      referenceRouteName: referenceRouteName == null && nullToAbsent
          ? const Value.absent()
          : Value(referenceRouteName),
      startedAt: Value(startedAt),
      endedAt: Value(endedAt),
      activeDurationSec: Value(activeDurationSec),
      totalDistanceM: Value(totalDistanceM),
      gpsPointCount: Value(gpsPointCount),
      photoCount: Value(photoCount),
      summaryNote: summaryNote == null && nullToAbsent
          ? const Value.absent()
          : Value(summaryNote),
      submittedAt: Value(submittedAt),
      serverReportCode: serverReportCode == null && nullToAbsent
          ? const Value.absent()
          : Value(serverReportCode),
      syncStatus: Value(syncStatus),
      lastSyncError: lastSyncError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncError),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      createdAt: Value(createdAt),
    );
  }

  factory PatrolReportRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PatrolReportRow(
      id: serializer.fromJson<String>(json['id']),
      patrolId: serializer.fromJson<String>(json['patrolId']),
      technicianId: serializer.fromJson<String>(json['technicianId']),
      technicianEmail: serializer.fromJson<String>(json['technicianEmail']),
      technicianName: serializer.fromJson<String>(json['technicianName']),
      routeCode: serializer.fromJson<String>(json['routeCode']),
      patrolName: serializer.fromJson<String>(json['patrolName']),
      initialNote: serializer.fromJson<String?>(json['initialNote']),
      referenceRouteName: serializer.fromJson<String?>(
        json['referenceRouteName'],
      ),
      startedAt: serializer.fromJson<String>(json['startedAt']),
      endedAt: serializer.fromJson<String>(json['endedAt']),
      activeDurationSec: serializer.fromJson<int>(json['activeDurationSec']),
      totalDistanceM: serializer.fromJson<double>(json['totalDistanceM']),
      gpsPointCount: serializer.fromJson<int>(json['gpsPointCount']),
      photoCount: serializer.fromJson<int>(json['photoCount']),
      summaryNote: serializer.fromJson<String?>(json['summaryNote']),
      submittedAt: serializer.fromJson<String>(json['submittedAt']),
      serverReportCode: serializer.fromJson<String?>(json['serverReportCode']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      lastSyncError: serializer.fromJson<String?>(json['lastSyncError']),
      syncedAt: serializer.fromJson<String?>(json['syncedAt']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'patrolId': serializer.toJson<String>(patrolId),
      'technicianId': serializer.toJson<String>(technicianId),
      'technicianEmail': serializer.toJson<String>(technicianEmail),
      'technicianName': serializer.toJson<String>(technicianName),
      'routeCode': serializer.toJson<String>(routeCode),
      'patrolName': serializer.toJson<String>(patrolName),
      'initialNote': serializer.toJson<String?>(initialNote),
      'referenceRouteName': serializer.toJson<String?>(referenceRouteName),
      'startedAt': serializer.toJson<String>(startedAt),
      'endedAt': serializer.toJson<String>(endedAt),
      'activeDurationSec': serializer.toJson<int>(activeDurationSec),
      'totalDistanceM': serializer.toJson<double>(totalDistanceM),
      'gpsPointCount': serializer.toJson<int>(gpsPointCount),
      'photoCount': serializer.toJson<int>(photoCount),
      'summaryNote': serializer.toJson<String?>(summaryNote),
      'submittedAt': serializer.toJson<String>(submittedAt),
      'serverReportCode': serializer.toJson<String?>(serverReportCode),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'lastSyncError': serializer.toJson<String?>(lastSyncError),
      'syncedAt': serializer.toJson<String?>(syncedAt),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  PatrolReportRow copyWith({
    String? id,
    String? patrolId,
    String? technicianId,
    String? technicianEmail,
    String? technicianName,
    String? routeCode,
    String? patrolName,
    Value<String?> initialNote = const Value.absent(),
    Value<String?> referenceRouteName = const Value.absent(),
    String? startedAt,
    String? endedAt,
    int? activeDurationSec,
    double? totalDistanceM,
    int? gpsPointCount,
    int? photoCount,
    Value<String?> summaryNote = const Value.absent(),
    String? submittedAt,
    Value<String?> serverReportCode = const Value.absent(),
    String? syncStatus,
    Value<String?> lastSyncError = const Value.absent(),
    Value<String?> syncedAt = const Value.absent(),
    String? createdAt,
  }) => PatrolReportRow(
    id: id ?? this.id,
    patrolId: patrolId ?? this.patrolId,
    technicianId: technicianId ?? this.technicianId,
    technicianEmail: technicianEmail ?? this.technicianEmail,
    technicianName: technicianName ?? this.technicianName,
    routeCode: routeCode ?? this.routeCode,
    patrolName: patrolName ?? this.patrolName,
    initialNote: initialNote.present ? initialNote.value : this.initialNote,
    referenceRouteName: referenceRouteName.present
        ? referenceRouteName.value
        : this.referenceRouteName,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt ?? this.endedAt,
    activeDurationSec: activeDurationSec ?? this.activeDurationSec,
    totalDistanceM: totalDistanceM ?? this.totalDistanceM,
    gpsPointCount: gpsPointCount ?? this.gpsPointCount,
    photoCount: photoCount ?? this.photoCount,
    summaryNote: summaryNote.present ? summaryNote.value : this.summaryNote,
    submittedAt: submittedAt ?? this.submittedAt,
    serverReportCode: serverReportCode.present
        ? serverReportCode.value
        : this.serverReportCode,
    syncStatus: syncStatus ?? this.syncStatus,
    lastSyncError: lastSyncError.present
        ? lastSyncError.value
        : this.lastSyncError,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  PatrolReportRow copyWithCompanion(PatrolReportsCompanion data) {
    return PatrolReportRow(
      id: data.id.present ? data.id.value : this.id,
      patrolId: data.patrolId.present ? data.patrolId.value : this.patrolId,
      technicianId: data.technicianId.present
          ? data.technicianId.value
          : this.technicianId,
      technicianEmail: data.technicianEmail.present
          ? data.technicianEmail.value
          : this.technicianEmail,
      technicianName: data.technicianName.present
          ? data.technicianName.value
          : this.technicianName,
      routeCode: data.routeCode.present ? data.routeCode.value : this.routeCode,
      patrolName: data.patrolName.present
          ? data.patrolName.value
          : this.patrolName,
      initialNote: data.initialNote.present
          ? data.initialNote.value
          : this.initialNote,
      referenceRouteName: data.referenceRouteName.present
          ? data.referenceRouteName.value
          : this.referenceRouteName,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      activeDurationSec: data.activeDurationSec.present
          ? data.activeDurationSec.value
          : this.activeDurationSec,
      totalDistanceM: data.totalDistanceM.present
          ? data.totalDistanceM.value
          : this.totalDistanceM,
      gpsPointCount: data.gpsPointCount.present
          ? data.gpsPointCount.value
          : this.gpsPointCount,
      photoCount: data.photoCount.present
          ? data.photoCount.value
          : this.photoCount,
      summaryNote: data.summaryNote.present
          ? data.summaryNote.value
          : this.summaryNote,
      submittedAt: data.submittedAt.present
          ? data.submittedAt.value
          : this.submittedAt,
      serverReportCode: data.serverReportCode.present
          ? data.serverReportCode.value
          : this.serverReportCode,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      lastSyncError: data.lastSyncError.present
          ? data.lastSyncError.value
          : this.lastSyncError,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PatrolReportRow(')
          ..write('id: $id, ')
          ..write('patrolId: $patrolId, ')
          ..write('technicianId: $technicianId, ')
          ..write('technicianEmail: $technicianEmail, ')
          ..write('technicianName: $technicianName, ')
          ..write('routeCode: $routeCode, ')
          ..write('patrolName: $patrolName, ')
          ..write('initialNote: $initialNote, ')
          ..write('referenceRouteName: $referenceRouteName, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('activeDurationSec: $activeDurationSec, ')
          ..write('totalDistanceM: $totalDistanceM, ')
          ..write('gpsPointCount: $gpsPointCount, ')
          ..write('photoCount: $photoCount, ')
          ..write('summaryNote: $summaryNote, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('serverReportCode: $serverReportCode, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('lastSyncError: $lastSyncError, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    patrolId,
    technicianId,
    technicianEmail,
    technicianName,
    routeCode,
    patrolName,
    initialNote,
    referenceRouteName,
    startedAt,
    endedAt,
    activeDurationSec,
    totalDistanceM,
    gpsPointCount,
    photoCount,
    summaryNote,
    submittedAt,
    serverReportCode,
    syncStatus,
    lastSyncError,
    syncedAt,
    createdAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PatrolReportRow &&
          other.id == this.id &&
          other.patrolId == this.patrolId &&
          other.technicianId == this.technicianId &&
          other.technicianEmail == this.technicianEmail &&
          other.technicianName == this.technicianName &&
          other.routeCode == this.routeCode &&
          other.patrolName == this.patrolName &&
          other.initialNote == this.initialNote &&
          other.referenceRouteName == this.referenceRouteName &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.activeDurationSec == this.activeDurationSec &&
          other.totalDistanceM == this.totalDistanceM &&
          other.gpsPointCount == this.gpsPointCount &&
          other.photoCount == this.photoCount &&
          other.summaryNote == this.summaryNote &&
          other.submittedAt == this.submittedAt &&
          other.serverReportCode == this.serverReportCode &&
          other.syncStatus == this.syncStatus &&
          other.lastSyncError == this.lastSyncError &&
          other.syncedAt == this.syncedAt &&
          other.createdAt == this.createdAt);
}

class PatrolReportsCompanion extends UpdateCompanion<PatrolReportRow> {
  final Value<String> id;
  final Value<String> patrolId;
  final Value<String> technicianId;
  final Value<String> technicianEmail;
  final Value<String> technicianName;
  final Value<String> routeCode;
  final Value<String> patrolName;
  final Value<String?> initialNote;
  final Value<String?> referenceRouteName;
  final Value<String> startedAt;
  final Value<String> endedAt;
  final Value<int> activeDurationSec;
  final Value<double> totalDistanceM;
  final Value<int> gpsPointCount;
  final Value<int> photoCount;
  final Value<String?> summaryNote;
  final Value<String> submittedAt;
  final Value<String?> serverReportCode;
  final Value<String> syncStatus;
  final Value<String?> lastSyncError;
  final Value<String?> syncedAt;
  final Value<String> createdAt;
  final Value<int> rowid;
  const PatrolReportsCompanion({
    this.id = const Value.absent(),
    this.patrolId = const Value.absent(),
    this.technicianId = const Value.absent(),
    this.technicianEmail = const Value.absent(),
    this.technicianName = const Value.absent(),
    this.routeCode = const Value.absent(),
    this.patrolName = const Value.absent(),
    this.initialNote = const Value.absent(),
    this.referenceRouteName = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.activeDurationSec = const Value.absent(),
    this.totalDistanceM = const Value.absent(),
    this.gpsPointCount = const Value.absent(),
    this.photoCount = const Value.absent(),
    this.summaryNote = const Value.absent(),
    this.submittedAt = const Value.absent(),
    this.serverReportCode = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.lastSyncError = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PatrolReportsCompanion.insert({
    required String id,
    required String patrolId,
    required String technicianId,
    required String technicianEmail,
    required String technicianName,
    required String routeCode,
    required String patrolName,
    this.initialNote = const Value.absent(),
    this.referenceRouteName = const Value.absent(),
    required String startedAt,
    required String endedAt,
    this.activeDurationSec = const Value.absent(),
    this.totalDistanceM = const Value.absent(),
    this.gpsPointCount = const Value.absent(),
    this.photoCount = const Value.absent(),
    this.summaryNote = const Value.absent(),
    required String submittedAt,
    this.serverReportCode = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.lastSyncError = const Value.absent(),
    this.syncedAt = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       patrolId = Value(patrolId),
       technicianId = Value(technicianId),
       technicianEmail = Value(technicianEmail),
       technicianName = Value(technicianName),
       routeCode = Value(routeCode),
       patrolName = Value(patrolName),
       startedAt = Value(startedAt),
       endedAt = Value(endedAt),
       submittedAt = Value(submittedAt),
       createdAt = Value(createdAt);
  static Insertable<PatrolReportRow> custom({
    Expression<String>? id,
    Expression<String>? patrolId,
    Expression<String>? technicianId,
    Expression<String>? technicianEmail,
    Expression<String>? technicianName,
    Expression<String>? routeCode,
    Expression<String>? patrolName,
    Expression<String>? initialNote,
    Expression<String>? referenceRouteName,
    Expression<String>? startedAt,
    Expression<String>? endedAt,
    Expression<int>? activeDurationSec,
    Expression<double>? totalDistanceM,
    Expression<int>? gpsPointCount,
    Expression<int>? photoCount,
    Expression<String>? summaryNote,
    Expression<String>? submittedAt,
    Expression<String>? serverReportCode,
    Expression<String>? syncStatus,
    Expression<String>? lastSyncError,
    Expression<String>? syncedAt,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (patrolId != null) 'patrol_id': patrolId,
      if (technicianId != null) 'technician_id': technicianId,
      if (technicianEmail != null) 'technician_email': technicianEmail,
      if (technicianName != null) 'technician_name': technicianName,
      if (routeCode != null) 'route_code': routeCode,
      if (patrolName != null) 'patrol_name': patrolName,
      if (initialNote != null) 'initial_note': initialNote,
      if (referenceRouteName != null)
        'reference_route_name': referenceRouteName,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (activeDurationSec != null) 'active_duration_sec': activeDurationSec,
      if (totalDistanceM != null) 'total_distance_m': totalDistanceM,
      if (gpsPointCount != null) 'gps_point_count': gpsPointCount,
      if (photoCount != null) 'photo_count': photoCount,
      if (summaryNote != null) 'summary_note': summaryNote,
      if (submittedAt != null) 'submitted_at': submittedAt,
      if (serverReportCode != null) 'server_report_code': serverReportCode,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (lastSyncError != null) 'last_sync_error': lastSyncError,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PatrolReportsCompanion copyWith({
    Value<String>? id,
    Value<String>? patrolId,
    Value<String>? technicianId,
    Value<String>? technicianEmail,
    Value<String>? technicianName,
    Value<String>? routeCode,
    Value<String>? patrolName,
    Value<String?>? initialNote,
    Value<String?>? referenceRouteName,
    Value<String>? startedAt,
    Value<String>? endedAt,
    Value<int>? activeDurationSec,
    Value<double>? totalDistanceM,
    Value<int>? gpsPointCount,
    Value<int>? photoCount,
    Value<String?>? summaryNote,
    Value<String>? submittedAt,
    Value<String?>? serverReportCode,
    Value<String>? syncStatus,
    Value<String?>? lastSyncError,
    Value<String?>? syncedAt,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return PatrolReportsCompanion(
      id: id ?? this.id,
      patrolId: patrolId ?? this.patrolId,
      technicianId: technicianId ?? this.technicianId,
      technicianEmail: technicianEmail ?? this.technicianEmail,
      technicianName: technicianName ?? this.technicianName,
      routeCode: routeCode ?? this.routeCode,
      patrolName: patrolName ?? this.patrolName,
      initialNote: initialNote ?? this.initialNote,
      referenceRouteName: referenceRouteName ?? this.referenceRouteName,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      activeDurationSec: activeDurationSec ?? this.activeDurationSec,
      totalDistanceM: totalDistanceM ?? this.totalDistanceM,
      gpsPointCount: gpsPointCount ?? this.gpsPointCount,
      photoCount: photoCount ?? this.photoCount,
      summaryNote: summaryNote ?? this.summaryNote,
      submittedAt: submittedAt ?? this.submittedAt,
      serverReportCode: serverReportCode ?? this.serverReportCode,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncError: lastSyncError ?? this.lastSyncError,
      syncedAt: syncedAt ?? this.syncedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (patrolId.present) {
      map['patrol_id'] = Variable<String>(patrolId.value);
    }
    if (technicianId.present) {
      map['technician_id'] = Variable<String>(technicianId.value);
    }
    if (technicianEmail.present) {
      map['technician_email'] = Variable<String>(technicianEmail.value);
    }
    if (technicianName.present) {
      map['technician_name'] = Variable<String>(technicianName.value);
    }
    if (routeCode.present) {
      map['route_code'] = Variable<String>(routeCode.value);
    }
    if (patrolName.present) {
      map['patrol_name'] = Variable<String>(patrolName.value);
    }
    if (initialNote.present) {
      map['initial_note'] = Variable<String>(initialNote.value);
    }
    if (referenceRouteName.present) {
      map['reference_route_name'] = Variable<String>(referenceRouteName.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<String>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<String>(endedAt.value);
    }
    if (activeDurationSec.present) {
      map['active_duration_sec'] = Variable<int>(activeDurationSec.value);
    }
    if (totalDistanceM.present) {
      map['total_distance_m'] = Variable<double>(totalDistanceM.value);
    }
    if (gpsPointCount.present) {
      map['gps_point_count'] = Variable<int>(gpsPointCount.value);
    }
    if (photoCount.present) {
      map['photo_count'] = Variable<int>(photoCount.value);
    }
    if (summaryNote.present) {
      map['summary_note'] = Variable<String>(summaryNote.value);
    }
    if (submittedAt.present) {
      map['submitted_at'] = Variable<String>(submittedAt.value);
    }
    if (serverReportCode.present) {
      map['server_report_code'] = Variable<String>(serverReportCode.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (lastSyncError.present) {
      map['last_sync_error'] = Variable<String>(lastSyncError.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<String>(syncedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PatrolReportsCompanion(')
          ..write('id: $id, ')
          ..write('patrolId: $patrolId, ')
          ..write('technicianId: $technicianId, ')
          ..write('technicianEmail: $technicianEmail, ')
          ..write('technicianName: $technicianName, ')
          ..write('routeCode: $routeCode, ')
          ..write('patrolName: $patrolName, ')
          ..write('initialNote: $initialNote, ')
          ..write('referenceRouteName: $referenceRouteName, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('activeDurationSec: $activeDurationSec, ')
          ..write('totalDistanceM: $totalDistanceM, ')
          ..write('gpsPointCount: $gpsPointCount, ')
          ..write('photoCount: $photoCount, ')
          ..write('summaryNote: $summaryNote, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('serverReportCode: $serverReportCode, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('lastSyncError: $lastSyncError, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxTable extends SyncOutbox
    with TableInfo<$SyncOutboxTable, SyncOutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    check: () => entityType.isIn(const <String>[
      'patrol_start',
      'gps_batch',
      'photo',
      'patrol_complete',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _patrolIdMeta = const VerificationMeta(
    'patrolId',
  );
  @override
  late final GeneratedColumn<String> patrolId = GeneratedColumn<String>(
    'patrol_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES patrol_sessions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    check: () => ComparableExpr(retryCount).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextRetryAtMeta = const VerificationMeta(
    'nextRetryAt',
  );
  @override
  late final GeneratedColumn<String> nextRetryAt = GeneratedColumn<String>(
    'next_retry_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    check: () =>
        status.isIn(const <String>['pending', 'in_progress', 'done', 'failed']),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    entityType,
    entityId,
    patrolId,
    retryCount,
    nextRetryAt,
    status,
    lastError,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncOutboxRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('patrol_id')) {
      context.handle(
        _patrolIdMeta,
        patrolId.isAcceptableOrUnknown(data['patrol_id']!, _patrolIdMeta),
      );
    } else if (isInserting) {
      context.missing(_patrolIdMeta);
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    if (data.containsKey('next_retry_at')) {
      context.handle(
        _nextRetryAtMeta,
        nextRetryAt.isAcceptableOrUnknown(
          data['next_retry_at']!,
          _nextRetryAtMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncOutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      patrolId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}patrol_id'],
      )!,
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
      nextRetryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}next_retry_at'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SyncOutboxTable createAlias(String alias) {
    return $SyncOutboxTable(attachedDatabase, alias);
  }
}

class SyncOutboxRow extends DataClass implements Insertable<SyncOutboxRow> {
  final String id;
  final String entityType;
  final String entityId;
  final String patrolId;
  final int retryCount;
  final String? nextRetryAt;
  final String status;
  final String? lastError;
  final String createdAt;
  final String updatedAt;
  const SyncOutboxRow({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.patrolId,
    required this.retryCount,
    this.nextRetryAt,
    required this.status,
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['patrol_id'] = Variable<String>(patrolId);
    map['retry_count'] = Variable<int>(retryCount);
    if (!nullToAbsent || nextRetryAt != null) {
      map['next_retry_at'] = Variable<String>(nextRetryAt);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<String>(createdAt);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  SyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxCompanion(
      id: Value(id),
      entityType: Value(entityType),
      entityId: Value(entityId),
      patrolId: Value(patrolId),
      retryCount: Value(retryCount),
      nextRetryAt: nextRetryAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextRetryAt),
      status: Value(status),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory SyncOutboxRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxRow(
      id: serializer.fromJson<String>(json['id']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      patrolId: serializer.fromJson<String>(json['patrolId']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      nextRetryAt: serializer.fromJson<String?>(json['nextRetryAt']),
      status: serializer.fromJson<String>(json['status']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'patrolId': serializer.toJson<String>(patrolId),
      'retryCount': serializer.toJson<int>(retryCount),
      'nextRetryAt': serializer.toJson<String?>(nextRetryAt),
      'status': serializer.toJson<String>(status),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<String>(createdAt),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  SyncOutboxRow copyWith({
    String? id,
    String? entityType,
    String? entityId,
    String? patrolId,
    int? retryCount,
    Value<String?> nextRetryAt = const Value.absent(),
    String? status,
    Value<String?> lastError = const Value.absent(),
    String? createdAt,
    String? updatedAt,
  }) => SyncOutboxRow(
    id: id ?? this.id,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    patrolId: patrolId ?? this.patrolId,
    retryCount: retryCount ?? this.retryCount,
    nextRetryAt: nextRetryAt.present ? nextRetryAt.value : this.nextRetryAt,
    status: status ?? this.status,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SyncOutboxRow copyWithCompanion(SyncOutboxCompanion data) {
    return SyncOutboxRow(
      id: data.id.present ? data.id.value : this.id,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      patrolId: data.patrolId.present ? data.patrolId.value : this.patrolId,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
      nextRetryAt: data.nextRetryAt.present
          ? data.nextRetryAt.value
          : this.nextRetryAt,
      status: data.status.present ? data.status.value : this.status,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxRow(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('patrolId: $patrolId, ')
          ..write('retryCount: $retryCount, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('status: $status, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    entityType,
    entityId,
    patrolId,
    retryCount,
    nextRetryAt,
    status,
    lastError,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxRow &&
          other.id == this.id &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.patrolId == this.patrolId &&
          other.retryCount == this.retryCount &&
          other.nextRetryAt == this.nextRetryAt &&
          other.status == this.status &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class SyncOutboxCompanion extends UpdateCompanion<SyncOutboxRow> {
  final Value<String> id;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> patrolId;
  final Value<int> retryCount;
  final Value<String?> nextRetryAt;
  final Value<String> status;
  final Value<String?> lastError;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const SyncOutboxCompanion({
    this.id = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.patrolId = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    this.status = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncOutboxCompanion.insert({
    required String id,
    required String entityType,
    required String entityId,
    required String patrolId,
    this.retryCount = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    this.status = const Value.absent(),
    this.lastError = const Value.absent(),
    required String createdAt,
    required String updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       entityType = Value(entityType),
       entityId = Value(entityId),
       patrolId = Value(patrolId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<SyncOutboxRow> custom({
    Expression<String>? id,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? patrolId,
    Expression<int>? retryCount,
    Expression<String>? nextRetryAt,
    Expression<String>? status,
    Expression<String>? lastError,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (patrolId != null) 'patrol_id': patrolId,
      if (retryCount != null) 'retry_count': retryCount,
      if (nextRetryAt != null) 'next_retry_at': nextRetryAt,
      if (status != null) 'status': status,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncOutboxCompanion copyWith({
    Value<String>? id,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? patrolId,
    Value<int>? retryCount,
    Value<String?>? nextRetryAt,
    Value<String>? status,
    Value<String?>? lastError,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return SyncOutboxCompanion(
      id: id ?? this.id,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      patrolId: patrolId ?? this.patrolId,
      retryCount: retryCount ?? this.retryCount,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
      status: status ?? this.status,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (patrolId.present) {
      map['patrol_id'] = Variable<String>(patrolId.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (nextRetryAt.present) {
      map['next_retry_at'] = Variable<String>(nextRetryAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxCompanion(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('patrolId: $patrolId, ')
          ..write('retryCount: $retryCount, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('status: $status, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $TechnicianSessionsTable technicianSessions =
      $TechnicianSessionsTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final $ReferenceRoutesTable referenceRoutes = $ReferenceRoutesTable(
    this,
  );
  late final $ReferenceWaypointsTable referenceWaypoints =
      $ReferenceWaypointsTable(this);
  late final $PatrolSessionsTable patrolSessions = $PatrolSessionsTable(this);
  late final $GpsPointsTable gpsPoints = $GpsPointsTable(this);
  late final $PatrolPhotosTable patrolPhotos = $PatrolPhotosTable(this);
  late final $PatrolReportsTable patrolReports = $PatrolReportsTable(this);
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  late final Index idxTechSessionsActive = Index(
    'idx_tech_sessions_active',
    'CREATE INDEX idx_tech_sessions_active ON technician_sessions (is_active)',
  );
  late final Index idxRefRoutesImported = Index(
    'idx_ref_routes_imported',
    'CREATE INDEX idx_ref_routes_imported ON reference_routes (imported_at DESC)',
  );
  late final Index idxRefWaypointsRouteSeq = Index(
    'idx_ref_waypoints_route_seq',
    'CREATE INDEX idx_ref_waypoints_route_seq ON reference_waypoints (route_id, sequence_no)',
  );
  late final Index idxPatrolStatus = Index(
    'idx_patrol_status',
    'CREATE INDEX idx_patrol_status ON patrol_sessions (status)',
  );
  late final Index idxPatrolSync = Index(
    'idx_patrol_sync',
    'CREATE INDEX idx_patrol_sync ON patrol_sessions (sync_status, updated_at)',
  );
  late final Index idxPatrolTechStarted = Index(
    'idx_patrol_tech_started',
    'CREATE INDEX idx_patrol_tech_started ON patrol_sessions (technician_id, started_at DESC)',
  );
  late final Index uqGpsPatrolSeq = Index(
    'uq_gps_patrol_seq',
    'CREATE UNIQUE INDEX uq_gps_patrol_seq ON gps_points (patrol_id, sequence_no)',
  );
  late final Index idxGpsSyncQueue = Index(
    'idx_gps_sync_queue',
    'CREATE INDEX idx_gps_sync_queue ON gps_points (sync_status, patrol_id, sequence_no)',
  );
  late final Index idxGpsPatrolSeg = Index(
    'idx_gps_patrol_seg',
    'CREATE INDEX idx_gps_patrol_seg ON gps_points (patrol_id, segment_index, sequence_no)',
  );
  late final Index idxPhotosPatrolCaptured = Index(
    'idx_photos_patrol_captured',
    'CREATE INDEX idx_photos_patrol_captured ON patrol_photos (patrol_id, captured_at)',
  );
  late final Index idxPhotosSyncQueue = Index(
    'idx_photos_sync_queue',
    'CREATE INDEX idx_photos_sync_queue ON patrol_photos (sync_status, created_at)',
  );
  late final Index idxPhotosRetention = Index(
    'idx_photos_retention',
    'CREATE INDEX idx_photos_retention ON patrol_photos (sync_status, local_file_deleted)',
  );
  late final Index idxReportsSyncQueue = Index(
    'idx_reports_sync_queue',
    'CREATE INDEX idx_reports_sync_queue ON patrol_reports (sync_status, submitted_at)',
  );
  late final Index idxReportsTechSubmitted = Index(
    'idx_reports_tech_submitted',
    'CREATE INDEX idx_reports_tech_submitted ON patrol_reports (technician_id, submitted_at DESC)',
  );
  late final Index idxOutboxDispatch = Index(
    'idx_outbox_dispatch',
    'CREATE INDEX idx_outbox_dispatch ON sync_outbox (status, next_retry_at, created_at)',
  );
  late final Index idxOutboxPatrol = Index(
    'idx_outbox_patrol',
    'CREATE INDEX idx_outbox_patrol ON sync_outbox (patrol_id, entity_type, status)',
  );
  late final TechnicianSessionDao technicianSessionDao = TechnicianSessionDao(
    this as AppDatabase,
  );
  late final AppSettingsDao appSettingsDao = AppSettingsDao(
    this as AppDatabase,
  );
  late final ReferenceRouteDao referenceRouteDao = ReferenceRouteDao(
    this as AppDatabase,
  );
  late final PatrolSessionDao patrolSessionDao = PatrolSessionDao(
    this as AppDatabase,
  );
  late final GpsPointDao gpsPointDao = GpsPointDao(this as AppDatabase);
  late final PatrolPhotoDao patrolPhotoDao = PatrolPhotoDao(
    this as AppDatabase,
  );
  late final PatrolReportDao patrolReportDao = PatrolReportDao(
    this as AppDatabase,
  );
  late final SyncOutboxDao syncOutboxDao = SyncOutboxDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    technicianSessions,
    appSettings,
    referenceRoutes,
    referenceWaypoints,
    patrolSessions,
    gpsPoints,
    patrolPhotos,
    patrolReports,
    syncOutbox,
    idxTechSessionsActive,
    idxRefRoutesImported,
    idxRefWaypointsRouteSeq,
    idxPatrolStatus,
    idxPatrolSync,
    idxPatrolTechStarted,
    uqGpsPatrolSeq,
    idxGpsSyncQueue,
    idxGpsPatrolSeg,
    idxPhotosPatrolCaptured,
    idxPhotosSyncQueue,
    idxPhotosRetention,
    idxReportsSyncQueue,
    idxReportsTechSubmitted,
    idxOutboxDispatch,
    idxOutboxPatrol,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reference_routes',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('reference_waypoints', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reference_routes',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('patrol_sessions', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'patrol_sessions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('gps_points', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'patrol_sessions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('patrol_photos', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'patrol_sessions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('patrol_reports', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'patrol_sessions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('sync_outbox', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$TechnicianSessionsTableCreateCompanionBuilder =
    TechnicianSessionsCompanion Function({
      required String technicianId,
      required String technicianEmail,
      required String technicianName,
      Value<String> authProvider,
      Value<String?> tokenExpiresAt,
      required String lastOnlineAuthAt,
      Value<int> isActive,
      required String createdAt,
      required String updatedAt,
      Value<int> rowid,
    });
typedef $$TechnicianSessionsTableUpdateCompanionBuilder =
    TechnicianSessionsCompanion Function({
      Value<String> technicianId,
      Value<String> technicianEmail,
      Value<String> technicianName,
      Value<String> authProvider,
      Value<String?> tokenExpiresAt,
      Value<String> lastOnlineAuthAt,
      Value<int> isActive,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<int> rowid,
    });

class $$TechnicianSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $TechnicianSessionsTable> {
  $$TechnicianSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get authProvider => $composableBuilder(
    column: $table.authProvider,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tokenExpiresAt => $composableBuilder(
    column: $table.tokenExpiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastOnlineAuthAt => $composableBuilder(
    column: $table.lastOnlineAuthAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TechnicianSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $TechnicianSessionsTable> {
  $$TechnicianSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get authProvider => $composableBuilder(
    column: $table.authProvider,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tokenExpiresAt => $composableBuilder(
    column: $table.tokenExpiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastOnlineAuthAt => $composableBuilder(
    column: $table.lastOnlineAuthAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TechnicianSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TechnicianSessionsTable> {
  $$TechnicianSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => column,
  );

  GeneratedColumn<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get authProvider => $composableBuilder(
    column: $table.authProvider,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tokenExpiresAt => $composableBuilder(
    column: $table.tokenExpiresAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastOnlineAuthAt => $composableBuilder(
    column: $table.lastOnlineAuthAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$TechnicianSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TechnicianSessionsTable,
          TechnicianSessionRow,
          $$TechnicianSessionsTableFilterComposer,
          $$TechnicianSessionsTableOrderingComposer,
          $$TechnicianSessionsTableAnnotationComposer,
          $$TechnicianSessionsTableCreateCompanionBuilder,
          $$TechnicianSessionsTableUpdateCompanionBuilder,
          (
            TechnicianSessionRow,
            BaseReferences<
              _$AppDatabase,
              $TechnicianSessionsTable,
              TechnicianSessionRow
            >,
          ),
          TechnicianSessionRow,
          PrefetchHooks Function()
        > {
  $$TechnicianSessionsTableTableManager(
    _$AppDatabase db,
    $TechnicianSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TechnicianSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TechnicianSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TechnicianSessionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> technicianId = const Value.absent(),
                Value<String> technicianEmail = const Value.absent(),
                Value<String> technicianName = const Value.absent(),
                Value<String> authProvider = const Value.absent(),
                Value<String?> tokenExpiresAt = const Value.absent(),
                Value<String> lastOnlineAuthAt = const Value.absent(),
                Value<int> isActive = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TechnicianSessionsCompanion(
                technicianId: technicianId,
                technicianEmail: technicianEmail,
                technicianName: technicianName,
                authProvider: authProvider,
                tokenExpiresAt: tokenExpiresAt,
                lastOnlineAuthAt: lastOnlineAuthAt,
                isActive: isActive,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String technicianId,
                required String technicianEmail,
                required String technicianName,
                Value<String> authProvider = const Value.absent(),
                Value<String?> tokenExpiresAt = const Value.absent(),
                required String lastOnlineAuthAt,
                Value<int> isActive = const Value.absent(),
                required String createdAt,
                required String updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => TechnicianSessionsCompanion.insert(
                technicianId: technicianId,
                technicianEmail: technicianEmail,
                technicianName: technicianName,
                authProvider: authProvider,
                tokenExpiresAt: tokenExpiresAt,
                lastOnlineAuthAt: lastOnlineAuthAt,
                isActive: isActive,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TechnicianSessionsTable, TechnicianSessionRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $TechnicianSessionsTable,
                    TechnicianSessionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TechnicianSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TechnicianSessionsTable,
      TechnicianSessionRow,
      $$TechnicianSessionsTableFilterComposer,
      $$TechnicianSessionsTableOrderingComposer,
      $$TechnicianSessionsTableAnnotationComposer,
      $$TechnicianSessionsTableCreateCompanionBuilder,
      $$TechnicianSessionsTableUpdateCompanionBuilder,
      (
        TechnicianSessionRow,
        BaseReferences<
          _$AppDatabase,
          $TechnicianSessionsTable,
          TechnicianSessionRow
        >,
      ),
      TechnicianSessionRow,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<int> id,
      Value<String> syncAdapterMode,
      Value<String?> directServerBaseUrl,
      Value<int> gpsIntervalSec,
      Value<double> gpsDistanceFilterM,
      Value<String> photoSyncMode,
      required String updatedAt,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<int> id,
      Value<String> syncAdapterMode,
      Value<String?> directServerBaseUrl,
      Value<int> gpsIntervalSec,
      Value<double> gpsDistanceFilterM,
      Value<String> photoSyncMode,
      Value<String> updatedAt,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncAdapterMode => $composableBuilder(
    column: $table.syncAdapterMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get directServerBaseUrl => $composableBuilder(
    column: $table.directServerBaseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get gpsIntervalSec => $composableBuilder(
    column: $table.gpsIntervalSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get gpsDistanceFilterM => $composableBuilder(
    column: $table.gpsDistanceFilterM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get photoSyncMode => $composableBuilder(
    column: $table.photoSyncMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncAdapterMode => $composableBuilder(
    column: $table.syncAdapterMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get directServerBaseUrl => $composableBuilder(
    column: $table.directServerBaseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get gpsIntervalSec => $composableBuilder(
    column: $table.gpsIntervalSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get gpsDistanceFilterM => $composableBuilder(
    column: $table.gpsDistanceFilterM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photoSyncMode => $composableBuilder(
    column: $table.photoSyncMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get syncAdapterMode => $composableBuilder(
    column: $table.syncAdapterMode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get directServerBaseUrl => $composableBuilder(
    column: $table.directServerBaseUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get gpsIntervalSec => $composableBuilder(
    column: $table.gpsIntervalSec,
    builder: (column) => column,
  );

  GeneratedColumn<double> get gpsDistanceFilterM => $composableBuilder(
    column: $table.gpsDistanceFilterM,
    builder: (column) => column,
  );

  GeneratedColumn<String> get photoSyncMode => $composableBuilder(
    column: $table.photoSyncMode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSettingsRow,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSettingsRow,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingsRow>,
          ),
          AppSettingsRow,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> syncAdapterMode = const Value.absent(),
                Value<String?> directServerBaseUrl = const Value.absent(),
                Value<int> gpsIntervalSec = const Value.absent(),
                Value<double> gpsDistanceFilterM = const Value.absent(),
                Value<String> photoSyncMode = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
              }) => AppSettingsCompanion(
                id: id,
                syncAdapterMode: syncAdapterMode,
                directServerBaseUrl: directServerBaseUrl,
                gpsIntervalSec: gpsIntervalSec,
                gpsDistanceFilterM: gpsDistanceFilterM,
                photoSyncMode: photoSyncMode,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> syncAdapterMode = const Value.absent(),
                Value<String?> directServerBaseUrl = const Value.absent(),
                Value<int> gpsIntervalSec = const Value.absent(),
                Value<double> gpsDistanceFilterM = const Value.absent(),
                Value<String> photoSyncMode = const Value.absent(),
                required String updatedAt,
              }) => AppSettingsCompanion.insert(
                id: id,
                syncAdapterMode: syncAdapterMode,
                directServerBaseUrl: directServerBaseUrl,
                gpsIntervalSec: gpsIntervalSec,
                gpsDistanceFilterM: gpsDistanceFilterM,
                photoSyncMode: photoSyncMode,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSettingsRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppSettingsTable,
                    AppSettingsRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSettingsRow,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSettingsRow,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingsRow>,
      ),
      AppSettingsRow,
      PrefetchHooks Function()
    >;
typedef $$ReferenceRoutesTableCreateCompanionBuilder =
    ReferenceRoutesCompanion Function({
      required String id,
      required String name,
      required String sourceFormat,
      required String originalFileName,
      required String polylinesJson,
      Value<int> waypointCount,
      required double minLat,
      required double maxLat,
      required double minLng,
      required double maxLng,
      required String importedAt,
      Value<int> rowid,
    });
typedef $$ReferenceRoutesTableUpdateCompanionBuilder =
    ReferenceRoutesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> sourceFormat,
      Value<String> originalFileName,
      Value<String> polylinesJson,
      Value<int> waypointCount,
      Value<double> minLat,
      Value<double> maxLat,
      Value<double> minLng,
      Value<double> maxLng,
      Value<String> importedAt,
      Value<int> rowid,
    });

final class $$ReferenceRoutesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ReferenceRoutesTable,
          ReferenceRouteRow
        > {
  $$ReferenceRoutesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<
    $ReferenceWaypointsTable,
    List<ReferenceWaypointRow>
  >
  _referenceWaypointsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.referenceWaypoints,
        aliasName: 'reference_routes__id__reference_waypoints__route_id',
      );

  $$ReferenceWaypointsTableProcessedTableManager get referenceWaypointsRefs {
    final manager = $$ReferenceWaypointsTableTableManager(
      $_db,
      $_db.referenceWaypoints,
    ).filter((f) => f.routeId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _referenceWaypointsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PatrolSessionsTable, List<PatrolSessionRow>>
  _patrolSessionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.patrolSessions,
    aliasName: 'reference_routes__id__patrol_sessions__reference_route_id',
  );

  $$PatrolSessionsTableProcessedTableManager get patrolSessionsRefs {
    final manager = $$PatrolSessionsTableTableManager($_db, $_db.patrolSessions)
        .filter(
          (f) => f.referenceRouteId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(_patrolSessionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ReferenceRoutesTableFilterComposer
    extends Composer<_$AppDatabase, $ReferenceRoutesTable> {
  $$ReferenceRoutesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceFormat => $composableBuilder(
    column: $table.sourceFormat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalFileName => $composableBuilder(
    column: $table.originalFileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get polylinesJson => $composableBuilder(
    column: $table.polylinesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get waypointCount => $composableBuilder(
    column: $table.waypointCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get minLat => $composableBuilder(
    column: $table.minLat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maxLat => $composableBuilder(
    column: $table.maxLat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get minLng => $composableBuilder(
    column: $table.minLng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maxLng => $composableBuilder(
    column: $table.maxLng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> referenceWaypointsRefs(
    Expression<bool> Function($$ReferenceWaypointsTableFilterComposer f) f,
  ) {
    final $$ReferenceWaypointsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.referenceWaypoints,
      getReferencedColumn: (t) => t.routeId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReferenceWaypointsTableFilterComposer(
            $db: $db,
            $table: $db.referenceWaypoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> patrolSessionsRefs(
    Expression<bool> Function($$PatrolSessionsTableFilterComposer f) f,
  ) {
    final $$PatrolSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.referenceRouteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableFilterComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReferenceRoutesTableOrderingComposer
    extends Composer<_$AppDatabase, $ReferenceRoutesTable> {
  $$ReferenceRoutesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceFormat => $composableBuilder(
    column: $table.sourceFormat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalFileName => $composableBuilder(
    column: $table.originalFileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get polylinesJson => $composableBuilder(
    column: $table.polylinesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get waypointCount => $composableBuilder(
    column: $table.waypointCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get minLat => $composableBuilder(
    column: $table.minLat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maxLat => $composableBuilder(
    column: $table.maxLat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get minLng => $composableBuilder(
    column: $table.minLng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maxLng => $composableBuilder(
    column: $table.maxLng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReferenceRoutesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReferenceRoutesTable> {
  $$ReferenceRoutesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get sourceFormat => $composableBuilder(
    column: $table.sourceFormat,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalFileName => $composableBuilder(
    column: $table.originalFileName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get polylinesJson => $composableBuilder(
    column: $table.polylinesJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get waypointCount => $composableBuilder(
    column: $table.waypointCount,
    builder: (column) => column,
  );

  GeneratedColumn<double> get minLat =>
      $composableBuilder(column: $table.minLat, builder: (column) => column);

  GeneratedColumn<double> get maxLat =>
      $composableBuilder(column: $table.maxLat, builder: (column) => column);

  GeneratedColumn<double> get minLng =>
      $composableBuilder(column: $table.minLng, builder: (column) => column);

  GeneratedColumn<double> get maxLng =>
      $composableBuilder(column: $table.maxLng, builder: (column) => column);

  GeneratedColumn<String> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  Expression<T> referenceWaypointsRefs<T extends Object>(
    Expression<T> Function($$ReferenceWaypointsTableAnnotationComposer a) f,
  ) {
    final $$ReferenceWaypointsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.referenceWaypoints,
          getReferencedColumn: (t) => t.routeId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReferenceWaypointsTableAnnotationComposer(
                $db: $db,
                $table: $db.referenceWaypoints,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> patrolSessionsRefs<T extends Object>(
    Expression<T> Function($$PatrolSessionsTableAnnotationComposer a) f,
  ) {
    final $$PatrolSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.referenceRouteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReferenceRoutesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReferenceRoutesTable,
          ReferenceRouteRow,
          $$ReferenceRoutesTableFilterComposer,
          $$ReferenceRoutesTableOrderingComposer,
          $$ReferenceRoutesTableAnnotationComposer,
          $$ReferenceRoutesTableCreateCompanionBuilder,
          $$ReferenceRoutesTableUpdateCompanionBuilder,
          (ReferenceRouteRow, $$ReferenceRoutesTableReferences),
          ReferenceRouteRow,
          PrefetchHooks Function({
            bool referenceWaypointsRefs,
            bool patrolSessionsRefs,
          })
        > {
  $$ReferenceRoutesTableTableManager(
    _$AppDatabase db,
    $ReferenceRoutesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReferenceRoutesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReferenceRoutesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReferenceRoutesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> sourceFormat = const Value.absent(),
                Value<String> originalFileName = const Value.absent(),
                Value<String> polylinesJson = const Value.absent(),
                Value<int> waypointCount = const Value.absent(),
                Value<double> minLat = const Value.absent(),
                Value<double> maxLat = const Value.absent(),
                Value<double> minLng = const Value.absent(),
                Value<double> maxLng = const Value.absent(),
                Value<String> importedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReferenceRoutesCompanion(
                id: id,
                name: name,
                sourceFormat: sourceFormat,
                originalFileName: originalFileName,
                polylinesJson: polylinesJson,
                waypointCount: waypointCount,
                minLat: minLat,
                maxLat: maxLat,
                minLng: minLng,
                maxLng: maxLng,
                importedAt: importedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String sourceFormat,
                required String originalFileName,
                required String polylinesJson,
                Value<int> waypointCount = const Value.absent(),
                required double minLat,
                required double maxLat,
                required double minLng,
                required double maxLng,
                required String importedAt,
                Value<int> rowid = const Value.absent(),
              }) => ReferenceRoutesCompanion.insert(
                id: id,
                name: name,
                sourceFormat: sourceFormat,
                originalFileName: originalFileName,
                polylinesJson: polylinesJson,
                waypointCount: waypointCount,
                minLat: minLat,
                maxLat: maxLat,
                minLng: minLng,
                maxLng: maxLng,
                importedAt: importedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReferenceRoutesTable, ReferenceRouteRow>(table),
                  $$ReferenceRoutesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({referenceWaypointsRefs = false, patrolSessionsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (referenceWaypointsRefs) db.referenceWaypoints,
                    if (patrolSessionsRefs) db.patrolSessions,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (referenceWaypointsRefs)
                        await $_getPrefetchedDataByColumns<
                          ReferenceRouteRow,
                          $ReferenceRoutesTable,
                          ReferenceWaypointRow,
                          $ReferenceWaypointsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ReferenceRoutesTableReferences
                              ._referenceWaypointsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReferenceRoutesTableReferences(
                                db,
                                table,
                                p0,
                              ).referenceWaypointsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'route_id',
                          typedResults: items,
                        ),
                      if (patrolSessionsRefs)
                        await $_getPrefetchedDataByColumns<
                          ReferenceRouteRow,
                          $ReferenceRoutesTable,
                          PatrolSessionRow,
                          $PatrolSessionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ReferenceRoutesTableReferences
                              ._patrolSessionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReferenceRoutesTableReferences(
                                db,
                                table,
                                p0,
                              ).patrolSessionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'reference_route_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ReferenceRoutesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReferenceRoutesTable,
      ReferenceRouteRow,
      $$ReferenceRoutesTableFilterComposer,
      $$ReferenceRoutesTableOrderingComposer,
      $$ReferenceRoutesTableAnnotationComposer,
      $$ReferenceRoutesTableCreateCompanionBuilder,
      $$ReferenceRoutesTableUpdateCompanionBuilder,
      (ReferenceRouteRow, $$ReferenceRoutesTableReferences),
      ReferenceRouteRow,
      PrefetchHooks Function({
        bool referenceWaypointsRefs,
        bool patrolSessionsRefs,
      })
    >;
typedef $$ReferenceWaypointsTableCreateCompanionBuilder =
    ReferenceWaypointsCompanion Function({
      required String id,
      required String routeId,
      required int sequenceNo,
      Value<String?> name,
      Value<String> waypointType,
      Value<String?> note,
      required double latitude,
      required double longitude,
      Value<double?> altitude,
      Value<int> rowid,
    });
typedef $$ReferenceWaypointsTableUpdateCompanionBuilder =
    ReferenceWaypointsCompanion Function({
      Value<String> id,
      Value<String> routeId,
      Value<int> sequenceNo,
      Value<String?> name,
      Value<String> waypointType,
      Value<String?> note,
      Value<double> latitude,
      Value<double> longitude,
      Value<double?> altitude,
      Value<int> rowid,
    });

final class $$ReferenceWaypointsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ReferenceWaypointsTable,
          ReferenceWaypointRow
        > {
  $$ReferenceWaypointsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ReferenceRoutesTable _routeIdTable(_$AppDatabase db) => db
      .referenceRoutes
      .createAlias('reference_waypoints__route_id__reference_routes__id');

  $$ReferenceRoutesTableProcessedTableManager get routeId {
    final $_column = $_itemColumn<String>('route_id')!;

    final manager = $$ReferenceRoutesTableTableManager(
      $_db,
      $_db.referenceRoutes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_routeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ReferenceWaypointsTableFilterComposer
    extends Composer<_$AppDatabase, $ReferenceWaypointsTable> {
  $$ReferenceWaypointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequenceNo => $composableBuilder(
    column: $table.sequenceNo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get waypointType => $composableBuilder(
    column: $table.waypointType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnFilters(column),
  );

  $$ReferenceRoutesTableFilterComposer get routeId {
    final $$ReferenceRoutesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routeId,
      referencedTable: $db.referenceRoutes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReferenceRoutesTableFilterComposer(
            $db: $db,
            $table: $db.referenceRoutes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReferenceWaypointsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReferenceWaypointsTable> {
  $$ReferenceWaypointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequenceNo => $composableBuilder(
    column: $table.sequenceNo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get waypointType => $composableBuilder(
    column: $table.waypointType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnOrderings(column),
  );

  $$ReferenceRoutesTableOrderingComposer get routeId {
    final $$ReferenceRoutesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routeId,
      referencedTable: $db.referenceRoutes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReferenceRoutesTableOrderingComposer(
            $db: $db,
            $table: $db.referenceRoutes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReferenceWaypointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReferenceWaypointsTable> {
  $$ReferenceWaypointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sequenceNo => $composableBuilder(
    column: $table.sequenceNo,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get waypointType => $composableBuilder(
    column: $table.waypointType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<double> get altitude =>
      $composableBuilder(column: $table.altitude, builder: (column) => column);

  $$ReferenceRoutesTableAnnotationComposer get routeId {
    final $$ReferenceRoutesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routeId,
      referencedTable: $db.referenceRoutes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReferenceRoutesTableAnnotationComposer(
            $db: $db,
            $table: $db.referenceRoutes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReferenceWaypointsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReferenceWaypointsTable,
          ReferenceWaypointRow,
          $$ReferenceWaypointsTableFilterComposer,
          $$ReferenceWaypointsTableOrderingComposer,
          $$ReferenceWaypointsTableAnnotationComposer,
          $$ReferenceWaypointsTableCreateCompanionBuilder,
          $$ReferenceWaypointsTableUpdateCompanionBuilder,
          (ReferenceWaypointRow, $$ReferenceWaypointsTableReferences),
          ReferenceWaypointRow,
          PrefetchHooks Function({bool routeId})
        > {
  $$ReferenceWaypointsTableTableManager(
    _$AppDatabase db,
    $ReferenceWaypointsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReferenceWaypointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReferenceWaypointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReferenceWaypointsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> routeId = const Value.absent(),
                Value<int> sequenceNo = const Value.absent(),
                Value<String?> name = const Value.absent(),
                Value<String> waypointType = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<double?> altitude = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReferenceWaypointsCompanion(
                id: id,
                routeId: routeId,
                sequenceNo: sequenceNo,
                name: name,
                waypointType: waypointType,
                note: note,
                latitude: latitude,
                longitude: longitude,
                altitude: altitude,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String routeId,
                required int sequenceNo,
                Value<String?> name = const Value.absent(),
                Value<String> waypointType = const Value.absent(),
                Value<String?> note = const Value.absent(),
                required double latitude,
                required double longitude,
                Value<double?> altitude = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReferenceWaypointsCompanion.insert(
                id: id,
                routeId: routeId,
                sequenceNo: sequenceNo,
                name: name,
                waypointType: waypointType,
                note: note,
                latitude: latitude,
                longitude: longitude,
                altitude: altitude,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReferenceWaypointsTable, ReferenceWaypointRow>(
                    table,
                  ),
                  $$ReferenceWaypointsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({routeId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (routeId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.routeId,
                                referencedTable:
                                    $$ReferenceWaypointsTableReferences
                                        ._routeIdTable(db),
                                referencedColumn:
                                    $$ReferenceWaypointsTableReferences
                                        ._routeIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ReferenceWaypointsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReferenceWaypointsTable,
      ReferenceWaypointRow,
      $$ReferenceWaypointsTableFilterComposer,
      $$ReferenceWaypointsTableOrderingComposer,
      $$ReferenceWaypointsTableAnnotationComposer,
      $$ReferenceWaypointsTableCreateCompanionBuilder,
      $$ReferenceWaypointsTableUpdateCompanionBuilder,
      (ReferenceWaypointRow, $$ReferenceWaypointsTableReferences),
      ReferenceWaypointRow,
      PrefetchHooks Function({bool routeId})
    >;
typedef $$PatrolSessionsTableCreateCompanionBuilder =
    PatrolSessionsCompanion Function({
      required String id,
      required String technicianId,
      required String technicianEmail,
      required String technicianName,
      required String routeCode,
      required String patrolName,
      Value<String?> initialNote,
      Value<String?> referenceRouteId,
      Value<String?> referenceRouteName,
      Value<String> status,
      Value<int> gpsIntervalSec,
      Value<double> gpsDistanceFilterM,
      required String startedAt,
      Value<String?> pausedAt,
      Value<String?> endedAt,
      Value<int> activeDurationSec,
      Value<double> totalDistanceM,
      Value<int> currentSegmentIndex,
      Value<String?> summaryNote,
      Value<String?> submittedAt,
      Value<String> syncStatus,
      Value<String?> lastSyncError,
      required String createdAt,
      required String updatedAt,
      Value<int> rowid,
    });
typedef $$PatrolSessionsTableUpdateCompanionBuilder =
    PatrolSessionsCompanion Function({
      Value<String> id,
      Value<String> technicianId,
      Value<String> technicianEmail,
      Value<String> technicianName,
      Value<String> routeCode,
      Value<String> patrolName,
      Value<String?> initialNote,
      Value<String?> referenceRouteId,
      Value<String?> referenceRouteName,
      Value<String> status,
      Value<int> gpsIntervalSec,
      Value<double> gpsDistanceFilterM,
      Value<String> startedAt,
      Value<String?> pausedAt,
      Value<String?> endedAt,
      Value<int> activeDurationSec,
      Value<double> totalDistanceM,
      Value<int> currentSegmentIndex,
      Value<String?> summaryNote,
      Value<String?> submittedAt,
      Value<String> syncStatus,
      Value<String?> lastSyncError,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<int> rowid,
    });

final class $$PatrolSessionsTableReferences
    extends
        BaseReferences<_$AppDatabase, $PatrolSessionsTable, PatrolSessionRow> {
  $$PatrolSessionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ReferenceRoutesTable _referenceRouteIdTable(_$AppDatabase db) => db
      .referenceRoutes
      .createAlias('patrol_sessions__reference_route_id__reference_routes__id');

  $$ReferenceRoutesTableProcessedTableManager? get referenceRouteId {
    final $_column = $_itemColumn<String>('reference_route_id');
    if ($_column == null) return null;
    final manager = $$ReferenceRoutesTableTableManager(
      $_db,
      $_db.referenceRoutes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_referenceRouteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$GpsPointsTable, List<GpsPointRow>>
  _gpsPointsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.gpsPoints,
    aliasName: 'patrol_sessions__id__gps_points__patrol_id',
  );

  $$GpsPointsTableProcessedTableManager get gpsPointsRefs {
    final manager = $$GpsPointsTableTableManager(
      $_db,
      $_db.gpsPoints,
    ).filter((f) => f.patrolId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_gpsPointsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PatrolPhotosTable, List<PatrolPhotoRow>>
  _patrolPhotosRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.patrolPhotos,
    aliasName: 'patrol_sessions__id__patrol_photos__patrol_id',
  );

  $$PatrolPhotosTableProcessedTableManager get patrolPhotosRefs {
    final manager = $$PatrolPhotosTableTableManager(
      $_db,
      $_db.patrolPhotos,
    ).filter((f) => f.patrolId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_patrolPhotosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PatrolReportsTable, List<PatrolReportRow>>
  _patrolReportsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.patrolReports,
    aliasName: 'patrol_sessions__id__patrol_reports__patrol_id',
  );

  $$PatrolReportsTableProcessedTableManager get patrolReportsRefs {
    final manager = $$PatrolReportsTableTableManager(
      $_db,
      $_db.patrolReports,
    ).filter((f) => f.patrolId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_patrolReportsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SyncOutboxTable, List<SyncOutboxRow>>
  _syncOutboxRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.syncOutbox,
    aliasName: 'patrol_sessions__id__sync_outbox__patrol_id',
  );

  $$SyncOutboxTableProcessedTableManager get syncOutboxRefs {
    final manager = $$SyncOutboxTableTableManager(
      $_db,
      $_db.syncOutbox,
    ).filter((f) => f.patrolId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_syncOutboxRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PatrolSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $PatrolSessionsTable> {
  $$PatrolSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routeCode => $composableBuilder(
    column: $table.routeCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get patrolName => $composableBuilder(
    column: $table.patrolName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get initialNote => $composableBuilder(
    column: $table.initialNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get referenceRouteName => $composableBuilder(
    column: $table.referenceRouteName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get gpsIntervalSec => $composableBuilder(
    column: $table.gpsIntervalSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get gpsDistanceFilterM => $composableBuilder(
    column: $table.gpsDistanceFilterM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pausedAt => $composableBuilder(
    column: $table.pausedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeDurationSec => $composableBuilder(
    column: $table.activeDurationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentSegmentIndex => $composableBuilder(
    column: $table.currentSegmentIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summaryNote => $composableBuilder(
    column: $table.summaryNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ReferenceRoutesTableFilterComposer get referenceRouteId {
    final $$ReferenceRoutesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.referenceRouteId,
      referencedTable: $db.referenceRoutes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReferenceRoutesTableFilterComposer(
            $db: $db,
            $table: $db.referenceRoutes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> gpsPointsRefs(
    Expression<bool> Function($$GpsPointsTableFilterComposer f) f,
  ) {
    final $$GpsPointsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.gpsPoints,
      getReferencedColumn: (t) => t.patrolId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GpsPointsTableFilterComposer(
            $db: $db,
            $table: $db.gpsPoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> patrolPhotosRefs(
    Expression<bool> Function($$PatrolPhotosTableFilterComposer f) f,
  ) {
    final $$PatrolPhotosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.patrolPhotos,
      getReferencedColumn: (t) => t.patrolId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolPhotosTableFilterComposer(
            $db: $db,
            $table: $db.patrolPhotos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> patrolReportsRefs(
    Expression<bool> Function($$PatrolReportsTableFilterComposer f) f,
  ) {
    final $$PatrolReportsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.patrolReports,
      getReferencedColumn: (t) => t.patrolId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolReportsTableFilterComposer(
            $db: $db,
            $table: $db.patrolReports,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> syncOutboxRefs(
    Expression<bool> Function($$SyncOutboxTableFilterComposer f) f,
  ) {
    final $$SyncOutboxTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.syncOutbox,
      getReferencedColumn: (t) => t.patrolId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SyncOutboxTableFilterComposer(
            $db: $db,
            $table: $db.syncOutbox,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PatrolSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $PatrolSessionsTable> {
  $$PatrolSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routeCode => $composableBuilder(
    column: $table.routeCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get patrolName => $composableBuilder(
    column: $table.patrolName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get initialNote => $composableBuilder(
    column: $table.initialNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get referenceRouteName => $composableBuilder(
    column: $table.referenceRouteName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get gpsIntervalSec => $composableBuilder(
    column: $table.gpsIntervalSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get gpsDistanceFilterM => $composableBuilder(
    column: $table.gpsDistanceFilterM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pausedAt => $composableBuilder(
    column: $table.pausedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeDurationSec => $composableBuilder(
    column: $table.activeDurationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentSegmentIndex => $composableBuilder(
    column: $table.currentSegmentIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summaryNote => $composableBuilder(
    column: $table.summaryNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ReferenceRoutesTableOrderingComposer get referenceRouteId {
    final $$ReferenceRoutesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.referenceRouteId,
      referencedTable: $db.referenceRoutes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReferenceRoutesTableOrderingComposer(
            $db: $db,
            $table: $db.referenceRoutes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PatrolSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PatrolSessionsTable> {
  $$PatrolSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => column,
  );

  GeneratedColumn<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get routeCode =>
      $composableBuilder(column: $table.routeCode, builder: (column) => column);

  GeneratedColumn<String> get patrolName => $composableBuilder(
    column: $table.patrolName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get initialNote => $composableBuilder(
    column: $table.initialNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get referenceRouteName => $composableBuilder(
    column: $table.referenceRouteName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get gpsIntervalSec => $composableBuilder(
    column: $table.gpsIntervalSec,
    builder: (column) => column,
  );

  GeneratedColumn<double> get gpsDistanceFilterM => $composableBuilder(
    column: $table.gpsDistanceFilterM,
    builder: (column) => column,
  );

  GeneratedColumn<String> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<String> get pausedAt =>
      $composableBuilder(column: $table.pausedAt, builder: (column) => column);

  GeneratedColumn<String> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<int> get activeDurationSec => $composableBuilder(
    column: $table.activeDurationSec,
    builder: (column) => column,
  );

  GeneratedColumn<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentSegmentIndex => $composableBuilder(
    column: $table.currentSegmentIndex,
    builder: (column) => column,
  );

  GeneratedColumn<String> get summaryNote => $composableBuilder(
    column: $table.summaryNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$ReferenceRoutesTableAnnotationComposer get referenceRouteId {
    final $$ReferenceRoutesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.referenceRouteId,
      referencedTable: $db.referenceRoutes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReferenceRoutesTableAnnotationComposer(
            $db: $db,
            $table: $db.referenceRoutes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> gpsPointsRefs<T extends Object>(
    Expression<T> Function($$GpsPointsTableAnnotationComposer a) f,
  ) {
    final $$GpsPointsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.gpsPoints,
      getReferencedColumn: (t) => t.patrolId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GpsPointsTableAnnotationComposer(
            $db: $db,
            $table: $db.gpsPoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> patrolPhotosRefs<T extends Object>(
    Expression<T> Function($$PatrolPhotosTableAnnotationComposer a) f,
  ) {
    final $$PatrolPhotosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.patrolPhotos,
      getReferencedColumn: (t) => t.patrolId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolPhotosTableAnnotationComposer(
            $db: $db,
            $table: $db.patrolPhotos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> patrolReportsRefs<T extends Object>(
    Expression<T> Function($$PatrolReportsTableAnnotationComposer a) f,
  ) {
    final $$PatrolReportsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.patrolReports,
      getReferencedColumn: (t) => t.patrolId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolReportsTableAnnotationComposer(
            $db: $db,
            $table: $db.patrolReports,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> syncOutboxRefs<T extends Object>(
    Expression<T> Function($$SyncOutboxTableAnnotationComposer a) f,
  ) {
    final $$SyncOutboxTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.syncOutbox,
      getReferencedColumn: (t) => t.patrolId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SyncOutboxTableAnnotationComposer(
            $db: $db,
            $table: $db.syncOutbox,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PatrolSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PatrolSessionsTable,
          PatrolSessionRow,
          $$PatrolSessionsTableFilterComposer,
          $$PatrolSessionsTableOrderingComposer,
          $$PatrolSessionsTableAnnotationComposer,
          $$PatrolSessionsTableCreateCompanionBuilder,
          $$PatrolSessionsTableUpdateCompanionBuilder,
          (PatrolSessionRow, $$PatrolSessionsTableReferences),
          PatrolSessionRow,
          PrefetchHooks Function({
            bool referenceRouteId,
            bool gpsPointsRefs,
            bool patrolPhotosRefs,
            bool patrolReportsRefs,
            bool syncOutboxRefs,
          })
        > {
  $$PatrolSessionsTableTableManager(
    _$AppDatabase db,
    $PatrolSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PatrolSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PatrolSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PatrolSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> technicianId = const Value.absent(),
                Value<String> technicianEmail = const Value.absent(),
                Value<String> technicianName = const Value.absent(),
                Value<String> routeCode = const Value.absent(),
                Value<String> patrolName = const Value.absent(),
                Value<String?> initialNote = const Value.absent(),
                Value<String?> referenceRouteId = const Value.absent(),
                Value<String?> referenceRouteName = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> gpsIntervalSec = const Value.absent(),
                Value<double> gpsDistanceFilterM = const Value.absent(),
                Value<String> startedAt = const Value.absent(),
                Value<String?> pausedAt = const Value.absent(),
                Value<String?> endedAt = const Value.absent(),
                Value<int> activeDurationSec = const Value.absent(),
                Value<double> totalDistanceM = const Value.absent(),
                Value<int> currentSegmentIndex = const Value.absent(),
                Value<String?> summaryNote = const Value.absent(),
                Value<String?> submittedAt = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String?> lastSyncError = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PatrolSessionsCompanion(
                id: id,
                technicianId: technicianId,
                technicianEmail: technicianEmail,
                technicianName: technicianName,
                routeCode: routeCode,
                patrolName: patrolName,
                initialNote: initialNote,
                referenceRouteId: referenceRouteId,
                referenceRouteName: referenceRouteName,
                status: status,
                gpsIntervalSec: gpsIntervalSec,
                gpsDistanceFilterM: gpsDistanceFilterM,
                startedAt: startedAt,
                pausedAt: pausedAt,
                endedAt: endedAt,
                activeDurationSec: activeDurationSec,
                totalDistanceM: totalDistanceM,
                currentSegmentIndex: currentSegmentIndex,
                summaryNote: summaryNote,
                submittedAt: submittedAt,
                syncStatus: syncStatus,
                lastSyncError: lastSyncError,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String technicianId,
                required String technicianEmail,
                required String technicianName,
                required String routeCode,
                required String patrolName,
                Value<String?> initialNote = const Value.absent(),
                Value<String?> referenceRouteId = const Value.absent(),
                Value<String?> referenceRouteName = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> gpsIntervalSec = const Value.absent(),
                Value<double> gpsDistanceFilterM = const Value.absent(),
                required String startedAt,
                Value<String?> pausedAt = const Value.absent(),
                Value<String?> endedAt = const Value.absent(),
                Value<int> activeDurationSec = const Value.absent(),
                Value<double> totalDistanceM = const Value.absent(),
                Value<int> currentSegmentIndex = const Value.absent(),
                Value<String?> summaryNote = const Value.absent(),
                Value<String?> submittedAt = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String?> lastSyncError = const Value.absent(),
                required String createdAt,
                required String updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PatrolSessionsCompanion.insert(
                id: id,
                technicianId: technicianId,
                technicianEmail: technicianEmail,
                technicianName: technicianName,
                routeCode: routeCode,
                patrolName: patrolName,
                initialNote: initialNote,
                referenceRouteId: referenceRouteId,
                referenceRouteName: referenceRouteName,
                status: status,
                gpsIntervalSec: gpsIntervalSec,
                gpsDistanceFilterM: gpsDistanceFilterM,
                startedAt: startedAt,
                pausedAt: pausedAt,
                endedAt: endedAt,
                activeDurationSec: activeDurationSec,
                totalDistanceM: totalDistanceM,
                currentSegmentIndex: currentSegmentIndex,
                summaryNote: summaryNote,
                submittedAt: submittedAt,
                syncStatus: syncStatus,
                lastSyncError: lastSyncError,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PatrolSessionsTable, PatrolSessionRow>(table),
                  $$PatrolSessionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                referenceRouteId = false,
                gpsPointsRefs = false,
                patrolPhotosRefs = false,
                patrolReportsRefs = false,
                syncOutboxRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (gpsPointsRefs) db.gpsPoints,
                    if (patrolPhotosRefs) db.patrolPhotos,
                    if (patrolReportsRefs) db.patrolReports,
                    if (syncOutboxRefs) db.syncOutbox,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (referenceRouteId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.referenceRouteId,
                                    referencedTable:
                                        $$PatrolSessionsTableReferences
                                            ._referenceRouteIdTable(db),
                                    referencedColumn:
                                        $$PatrolSessionsTableReferences
                                            ._referenceRouteIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (gpsPointsRefs)
                        await $_getPrefetchedDataByColumns<
                          PatrolSessionRow,
                          $PatrolSessionsTable,
                          GpsPointRow,
                          $GpsPointsTable
                        >(
                          currentTable: table,
                          referencedTable: $$PatrolSessionsTableReferences
                              ._gpsPointsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PatrolSessionsTableReferences(
                                db,
                                table,
                                p0,
                              ).gpsPointsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'patrol_id',
                          typedResults: items,
                        ),
                      if (patrolPhotosRefs)
                        await $_getPrefetchedDataByColumns<
                          PatrolSessionRow,
                          $PatrolSessionsTable,
                          PatrolPhotoRow,
                          $PatrolPhotosTable
                        >(
                          currentTable: table,
                          referencedTable: $$PatrolSessionsTableReferences
                              ._patrolPhotosRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PatrolSessionsTableReferences(
                                db,
                                table,
                                p0,
                              ).patrolPhotosRefs,
                          currentColumn: 'id',
                          referencedColumn: 'patrol_id',
                          typedResults: items,
                        ),
                      if (patrolReportsRefs)
                        await $_getPrefetchedDataByColumns<
                          PatrolSessionRow,
                          $PatrolSessionsTable,
                          PatrolReportRow,
                          $PatrolReportsTable
                        >(
                          currentTable: table,
                          referencedTable: $$PatrolSessionsTableReferences
                              ._patrolReportsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PatrolSessionsTableReferences(
                                db,
                                table,
                                p0,
                              ).patrolReportsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'patrol_id',
                          typedResults: items,
                        ),
                      if (syncOutboxRefs)
                        await $_getPrefetchedDataByColumns<
                          PatrolSessionRow,
                          $PatrolSessionsTable,
                          SyncOutboxRow,
                          $SyncOutboxTable
                        >(
                          currentTable: table,
                          referencedTable: $$PatrolSessionsTableReferences
                              ._syncOutboxRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PatrolSessionsTableReferences(
                                db,
                                table,
                                p0,
                              ).syncOutboxRefs,
                          currentColumn: 'id',
                          referencedColumn: 'patrol_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PatrolSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PatrolSessionsTable,
      PatrolSessionRow,
      $$PatrolSessionsTableFilterComposer,
      $$PatrolSessionsTableOrderingComposer,
      $$PatrolSessionsTableAnnotationComposer,
      $$PatrolSessionsTableCreateCompanionBuilder,
      $$PatrolSessionsTableUpdateCompanionBuilder,
      (PatrolSessionRow, $$PatrolSessionsTableReferences),
      PatrolSessionRow,
      PrefetchHooks Function({
        bool referenceRouteId,
        bool gpsPointsRefs,
        bool patrolPhotosRefs,
        bool patrolReportsRefs,
        bool syncOutboxRefs,
      })
    >;
typedef $$GpsPointsTableCreateCompanionBuilder =
    GpsPointsCompanion Function({
      required String id,
      required String patrolId,
      required int sequenceNo,
      Value<int> segmentIndex,
      required double latitude,
      required double longitude,
      Value<double> altitude,
      Value<double> accuracy,
      Value<double> speed,
      required String timestamp,
      Value<String> syncStatus,
      Value<String?> syncedAt,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$GpsPointsTableUpdateCompanionBuilder =
    GpsPointsCompanion Function({
      Value<String> id,
      Value<String> patrolId,
      Value<int> sequenceNo,
      Value<int> segmentIndex,
      Value<double> latitude,
      Value<double> longitude,
      Value<double> altitude,
      Value<double> accuracy,
      Value<double> speed,
      Value<String> timestamp,
      Value<String> syncStatus,
      Value<String?> syncedAt,
      Value<String> createdAt,
      Value<int> rowid,
    });

final class $$GpsPointsTableReferences
    extends BaseReferences<_$AppDatabase, $GpsPointsTable, GpsPointRow> {
  $$GpsPointsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PatrolSessionsTable _patrolIdTable(_$AppDatabase db) => db
      .patrolSessions
      .createAlias('gps_points__patrol_id__patrol_sessions__id');

  $$PatrolSessionsTableProcessedTableManager get patrolId {
    final $_column = $_itemColumn<String>('patrol_id')!;

    final manager = $$PatrolSessionsTableTableManager(
      $_db,
      $_db.patrolSessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_patrolIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$GpsPointsTableFilterComposer
    extends Composer<_$AppDatabase, $GpsPointsTable> {
  $$GpsPointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequenceNo => $composableBuilder(
    column: $table.sequenceNo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get segmentIndex => $composableBuilder(
    column: $table.segmentIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speed => $composableBuilder(
    column: $table.speed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PatrolSessionsTableFilterComposer get patrolId {
    final $$PatrolSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableFilterComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GpsPointsTableOrderingComposer
    extends Composer<_$AppDatabase, $GpsPointsTable> {
  $$GpsPointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequenceNo => $composableBuilder(
    column: $table.sequenceNo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get segmentIndex => $composableBuilder(
    column: $table.segmentIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speed => $composableBuilder(
    column: $table.speed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PatrolSessionsTableOrderingComposer get patrolId {
    final $$PatrolSessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableOrderingComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GpsPointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $GpsPointsTable> {
  $$GpsPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sequenceNo => $composableBuilder(
    column: $table.sequenceNo,
    builder: (column) => column,
  );

  GeneratedColumn<int> get segmentIndex => $composableBuilder(
    column: $table.segmentIndex,
    builder: (column) => column,
  );

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<double> get altitude =>
      $composableBuilder(column: $table.altitude, builder: (column) => column);

  GeneratedColumn<double> get accuracy =>
      $composableBuilder(column: $table.accuracy, builder: (column) => column);

  GeneratedColumn<double> get speed =>
      $composableBuilder(column: $table.speed, builder: (column) => column);

  GeneratedColumn<String> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$PatrolSessionsTableAnnotationComposer get patrolId {
    final $$PatrolSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GpsPointsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GpsPointsTable,
          GpsPointRow,
          $$GpsPointsTableFilterComposer,
          $$GpsPointsTableOrderingComposer,
          $$GpsPointsTableAnnotationComposer,
          $$GpsPointsTableCreateCompanionBuilder,
          $$GpsPointsTableUpdateCompanionBuilder,
          (GpsPointRow, $$GpsPointsTableReferences),
          GpsPointRow,
          PrefetchHooks Function({bool patrolId})
        > {
  $$GpsPointsTableTableManager(_$AppDatabase db, $GpsPointsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GpsPointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GpsPointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GpsPointsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> patrolId = const Value.absent(),
                Value<int> sequenceNo = const Value.absent(),
                Value<int> segmentIndex = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<double> altitude = const Value.absent(),
                Value<double> accuracy = const Value.absent(),
                Value<double> speed = const Value.absent(),
                Value<String> timestamp = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String?> syncedAt = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GpsPointsCompanion(
                id: id,
                patrolId: patrolId,
                sequenceNo: sequenceNo,
                segmentIndex: segmentIndex,
                latitude: latitude,
                longitude: longitude,
                altitude: altitude,
                accuracy: accuracy,
                speed: speed,
                timestamp: timestamp,
                syncStatus: syncStatus,
                syncedAt: syncedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String patrolId,
                required int sequenceNo,
                Value<int> segmentIndex = const Value.absent(),
                required double latitude,
                required double longitude,
                Value<double> altitude = const Value.absent(),
                Value<double> accuracy = const Value.absent(),
                Value<double> speed = const Value.absent(),
                required String timestamp,
                Value<String> syncStatus = const Value.absent(),
                Value<String?> syncedAt = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => GpsPointsCompanion.insert(
                id: id,
                patrolId: patrolId,
                sequenceNo: sequenceNo,
                segmentIndex: segmentIndex,
                latitude: latitude,
                longitude: longitude,
                altitude: altitude,
                accuracy: accuracy,
                speed: speed,
                timestamp: timestamp,
                syncStatus: syncStatus,
                syncedAt: syncedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GpsPointsTable, GpsPointRow>(table),
                  $$GpsPointsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({patrolId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (patrolId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.patrolId,
                                referencedTable: $$GpsPointsTableReferences
                                    ._patrolIdTable(db),
                                referencedColumn: $$GpsPointsTableReferences
                                    ._patrolIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$GpsPointsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GpsPointsTable,
      GpsPointRow,
      $$GpsPointsTableFilterComposer,
      $$GpsPointsTableOrderingComposer,
      $$GpsPointsTableAnnotationComposer,
      $$GpsPointsTableCreateCompanionBuilder,
      $$GpsPointsTableUpdateCompanionBuilder,
      (GpsPointRow, $$GpsPointsTableReferences),
      GpsPointRow,
      PrefetchHooks Function({bool patrolId})
    >;
typedef $$PatrolPhotosTableCreateCompanionBuilder =
    PatrolPhotosCompanion Function({
      required String id,
      required String patrolId,
      required String localFilePath,
      Value<int> localFileDeleted,
      required String fileName,
      required int fileSizeBytes,
      required String fileSha256,
      Value<String?> remoteStoragePath,
      required double latitude,
      required double longitude,
      Value<double?> altitude,
      required String capturedAt,
      required String watermarkText,
      Value<int> exifWritten,
      Value<String?> note,
      Value<String> syncStatus,
      Value<String?> lastSyncError,
      Value<String?> syncedAt,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$PatrolPhotosTableUpdateCompanionBuilder =
    PatrolPhotosCompanion Function({
      Value<String> id,
      Value<String> patrolId,
      Value<String> localFilePath,
      Value<int> localFileDeleted,
      Value<String> fileName,
      Value<int> fileSizeBytes,
      Value<String> fileSha256,
      Value<String?> remoteStoragePath,
      Value<double> latitude,
      Value<double> longitude,
      Value<double?> altitude,
      Value<String> capturedAt,
      Value<String> watermarkText,
      Value<int> exifWritten,
      Value<String?> note,
      Value<String> syncStatus,
      Value<String?> lastSyncError,
      Value<String?> syncedAt,
      Value<String> createdAt,
      Value<int> rowid,
    });

final class $$PatrolPhotosTableReferences
    extends BaseReferences<_$AppDatabase, $PatrolPhotosTable, PatrolPhotoRow> {
  $$PatrolPhotosTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PatrolSessionsTable _patrolIdTable(_$AppDatabase db) => db
      .patrolSessions
      .createAlias('patrol_photos__patrol_id__patrol_sessions__id');

  $$PatrolSessionsTableProcessedTableManager get patrolId {
    final $_column = $_itemColumn<String>('patrol_id')!;

    final manager = $$PatrolSessionsTableTableManager(
      $_db,
      $_db.patrolSessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_patrolIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PatrolPhotosTableFilterComposer
    extends Composer<_$AppDatabase, $PatrolPhotosTable> {
  $$PatrolPhotosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localFilePath => $composableBuilder(
    column: $table.localFilePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get localFileDeleted => $composableBuilder(
    column: $table.localFileDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileSha256 => $composableBuilder(
    column: $table.fileSha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteStoragePath => $composableBuilder(
    column: $table.remoteStoragePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get watermarkText => $composableBuilder(
    column: $table.watermarkText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get exifWritten => $composableBuilder(
    column: $table.exifWritten,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PatrolSessionsTableFilterComposer get patrolId {
    final $$PatrolSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableFilterComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PatrolPhotosTableOrderingComposer
    extends Composer<_$AppDatabase, $PatrolPhotosTable> {
  $$PatrolPhotosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localFilePath => $composableBuilder(
    column: $table.localFilePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get localFileDeleted => $composableBuilder(
    column: $table.localFileDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileSha256 => $composableBuilder(
    column: $table.fileSha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteStoragePath => $composableBuilder(
    column: $table.remoteStoragePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get watermarkText => $composableBuilder(
    column: $table.watermarkText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get exifWritten => $composableBuilder(
    column: $table.exifWritten,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PatrolSessionsTableOrderingComposer get patrolId {
    final $$PatrolSessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableOrderingComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PatrolPhotosTableAnnotationComposer
    extends Composer<_$AppDatabase, $PatrolPhotosTable> {
  $$PatrolPhotosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get localFilePath => $composableBuilder(
    column: $table.localFilePath,
    builder: (column) => column,
  );

  GeneratedColumn<int> get localFileDeleted => $composableBuilder(
    column: $table.localFileDeleted,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fileSha256 => $composableBuilder(
    column: $table.fileSha256,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteStoragePath => $composableBuilder(
    column: $table.remoteStoragePath,
    builder: (column) => column,
  );

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<double> get altitude =>
      $composableBuilder(column: $table.altitude, builder: (column) => column);

  GeneratedColumn<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get watermarkText => $composableBuilder(
    column: $table.watermarkText,
    builder: (column) => column,
  );

  GeneratedColumn<int> get exifWritten => $composableBuilder(
    column: $table.exifWritten,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$PatrolSessionsTableAnnotationComposer get patrolId {
    final $$PatrolSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PatrolPhotosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PatrolPhotosTable,
          PatrolPhotoRow,
          $$PatrolPhotosTableFilterComposer,
          $$PatrolPhotosTableOrderingComposer,
          $$PatrolPhotosTableAnnotationComposer,
          $$PatrolPhotosTableCreateCompanionBuilder,
          $$PatrolPhotosTableUpdateCompanionBuilder,
          (PatrolPhotoRow, $$PatrolPhotosTableReferences),
          PatrolPhotoRow,
          PrefetchHooks Function({bool patrolId})
        > {
  $$PatrolPhotosTableTableManager(_$AppDatabase db, $PatrolPhotosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PatrolPhotosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PatrolPhotosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PatrolPhotosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> patrolId = const Value.absent(),
                Value<String> localFilePath = const Value.absent(),
                Value<int> localFileDeleted = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<int> fileSizeBytes = const Value.absent(),
                Value<String> fileSha256 = const Value.absent(),
                Value<String?> remoteStoragePath = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<double?> altitude = const Value.absent(),
                Value<String> capturedAt = const Value.absent(),
                Value<String> watermarkText = const Value.absent(),
                Value<int> exifWritten = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String?> lastSyncError = const Value.absent(),
                Value<String?> syncedAt = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PatrolPhotosCompanion(
                id: id,
                patrolId: patrolId,
                localFilePath: localFilePath,
                localFileDeleted: localFileDeleted,
                fileName: fileName,
                fileSizeBytes: fileSizeBytes,
                fileSha256: fileSha256,
                remoteStoragePath: remoteStoragePath,
                latitude: latitude,
                longitude: longitude,
                altitude: altitude,
                capturedAt: capturedAt,
                watermarkText: watermarkText,
                exifWritten: exifWritten,
                note: note,
                syncStatus: syncStatus,
                lastSyncError: lastSyncError,
                syncedAt: syncedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String patrolId,
                required String localFilePath,
                Value<int> localFileDeleted = const Value.absent(),
                required String fileName,
                required int fileSizeBytes,
                required String fileSha256,
                Value<String?> remoteStoragePath = const Value.absent(),
                required double latitude,
                required double longitude,
                Value<double?> altitude = const Value.absent(),
                required String capturedAt,
                required String watermarkText,
                Value<int> exifWritten = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String?> lastSyncError = const Value.absent(),
                Value<String?> syncedAt = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PatrolPhotosCompanion.insert(
                id: id,
                patrolId: patrolId,
                localFilePath: localFilePath,
                localFileDeleted: localFileDeleted,
                fileName: fileName,
                fileSizeBytes: fileSizeBytes,
                fileSha256: fileSha256,
                remoteStoragePath: remoteStoragePath,
                latitude: latitude,
                longitude: longitude,
                altitude: altitude,
                capturedAt: capturedAt,
                watermarkText: watermarkText,
                exifWritten: exifWritten,
                note: note,
                syncStatus: syncStatus,
                lastSyncError: lastSyncError,
                syncedAt: syncedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PatrolPhotosTable, PatrolPhotoRow>(table),
                  $$PatrolPhotosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({patrolId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (patrolId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.patrolId,
                                referencedTable: $$PatrolPhotosTableReferences
                                    ._patrolIdTable(db),
                                referencedColumn: $$PatrolPhotosTableReferences
                                    ._patrolIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PatrolPhotosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PatrolPhotosTable,
      PatrolPhotoRow,
      $$PatrolPhotosTableFilterComposer,
      $$PatrolPhotosTableOrderingComposer,
      $$PatrolPhotosTableAnnotationComposer,
      $$PatrolPhotosTableCreateCompanionBuilder,
      $$PatrolPhotosTableUpdateCompanionBuilder,
      (PatrolPhotoRow, $$PatrolPhotosTableReferences),
      PatrolPhotoRow,
      PrefetchHooks Function({bool patrolId})
    >;
typedef $$PatrolReportsTableCreateCompanionBuilder =
    PatrolReportsCompanion Function({
      required String id,
      required String patrolId,
      required String technicianId,
      required String technicianEmail,
      required String technicianName,
      required String routeCode,
      required String patrolName,
      Value<String?> initialNote,
      Value<String?> referenceRouteName,
      required String startedAt,
      required String endedAt,
      Value<int> activeDurationSec,
      Value<double> totalDistanceM,
      Value<int> gpsPointCount,
      Value<int> photoCount,
      Value<String?> summaryNote,
      required String submittedAt,
      Value<String?> serverReportCode,
      Value<String> syncStatus,
      Value<String?> lastSyncError,
      Value<String?> syncedAt,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$PatrolReportsTableUpdateCompanionBuilder =
    PatrolReportsCompanion Function({
      Value<String> id,
      Value<String> patrolId,
      Value<String> technicianId,
      Value<String> technicianEmail,
      Value<String> technicianName,
      Value<String> routeCode,
      Value<String> patrolName,
      Value<String?> initialNote,
      Value<String?> referenceRouteName,
      Value<String> startedAt,
      Value<String> endedAt,
      Value<int> activeDurationSec,
      Value<double> totalDistanceM,
      Value<int> gpsPointCount,
      Value<int> photoCount,
      Value<String?> summaryNote,
      Value<String> submittedAt,
      Value<String?> serverReportCode,
      Value<String> syncStatus,
      Value<String?> lastSyncError,
      Value<String?> syncedAt,
      Value<String> createdAt,
      Value<int> rowid,
    });

final class $$PatrolReportsTableReferences
    extends
        BaseReferences<_$AppDatabase, $PatrolReportsTable, PatrolReportRow> {
  $$PatrolReportsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PatrolSessionsTable _patrolIdTable(_$AppDatabase db) => db
      .patrolSessions
      .createAlias('patrol_reports__patrol_id__patrol_sessions__id');

  $$PatrolSessionsTableProcessedTableManager get patrolId {
    final $_column = $_itemColumn<String>('patrol_id')!;

    final manager = $$PatrolSessionsTableTableManager(
      $_db,
      $_db.patrolSessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_patrolIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PatrolReportsTableFilterComposer
    extends Composer<_$AppDatabase, $PatrolReportsTable> {
  $$PatrolReportsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routeCode => $composableBuilder(
    column: $table.routeCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get patrolName => $composableBuilder(
    column: $table.patrolName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get initialNote => $composableBuilder(
    column: $table.initialNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get referenceRouteName => $composableBuilder(
    column: $table.referenceRouteName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeDurationSec => $composableBuilder(
    column: $table.activeDurationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get gpsPointCount => $composableBuilder(
    column: $table.gpsPointCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summaryNote => $composableBuilder(
    column: $table.summaryNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverReportCode => $composableBuilder(
    column: $table.serverReportCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PatrolSessionsTableFilterComposer get patrolId {
    final $$PatrolSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableFilterComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PatrolReportsTableOrderingComposer
    extends Composer<_$AppDatabase, $PatrolReportsTable> {
  $$PatrolReportsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routeCode => $composableBuilder(
    column: $table.routeCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get patrolName => $composableBuilder(
    column: $table.patrolName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get initialNote => $composableBuilder(
    column: $table.initialNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get referenceRouteName => $composableBuilder(
    column: $table.referenceRouteName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeDurationSec => $composableBuilder(
    column: $table.activeDurationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get gpsPointCount => $composableBuilder(
    column: $table.gpsPointCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summaryNote => $composableBuilder(
    column: $table.summaryNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverReportCode => $composableBuilder(
    column: $table.serverReportCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PatrolSessionsTableOrderingComposer get patrolId {
    final $$PatrolSessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableOrderingComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PatrolReportsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PatrolReportsTable> {
  $$PatrolReportsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get technicianId => $composableBuilder(
    column: $table.technicianId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get technicianEmail => $composableBuilder(
    column: $table.technicianEmail,
    builder: (column) => column,
  );

  GeneratedColumn<String> get technicianName => $composableBuilder(
    column: $table.technicianName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get routeCode =>
      $composableBuilder(column: $table.routeCode, builder: (column) => column);

  GeneratedColumn<String> get patrolName => $composableBuilder(
    column: $table.patrolName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get initialNote => $composableBuilder(
    column: $table.initialNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get referenceRouteName => $composableBuilder(
    column: $table.referenceRouteName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<String> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<int> get activeDurationSec => $composableBuilder(
    column: $table.activeDurationSec,
    builder: (column) => column,
  );

  GeneratedColumn<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => column,
  );

  GeneratedColumn<int> get gpsPointCount => $composableBuilder(
    column: $table.gpsPointCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get summaryNote => $composableBuilder(
    column: $table.summaryNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverReportCode => $composableBuilder(
    column: $table.serverReportCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastSyncError => $composableBuilder(
    column: $table.lastSyncError,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$PatrolSessionsTableAnnotationComposer get patrolId {
    final $$PatrolSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PatrolReportsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PatrolReportsTable,
          PatrolReportRow,
          $$PatrolReportsTableFilterComposer,
          $$PatrolReportsTableOrderingComposer,
          $$PatrolReportsTableAnnotationComposer,
          $$PatrolReportsTableCreateCompanionBuilder,
          $$PatrolReportsTableUpdateCompanionBuilder,
          (PatrolReportRow, $$PatrolReportsTableReferences),
          PatrolReportRow,
          PrefetchHooks Function({bool patrolId})
        > {
  $$PatrolReportsTableTableManager(_$AppDatabase db, $PatrolReportsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PatrolReportsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PatrolReportsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PatrolReportsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> patrolId = const Value.absent(),
                Value<String> technicianId = const Value.absent(),
                Value<String> technicianEmail = const Value.absent(),
                Value<String> technicianName = const Value.absent(),
                Value<String> routeCode = const Value.absent(),
                Value<String> patrolName = const Value.absent(),
                Value<String?> initialNote = const Value.absent(),
                Value<String?> referenceRouteName = const Value.absent(),
                Value<String> startedAt = const Value.absent(),
                Value<String> endedAt = const Value.absent(),
                Value<int> activeDurationSec = const Value.absent(),
                Value<double> totalDistanceM = const Value.absent(),
                Value<int> gpsPointCount = const Value.absent(),
                Value<int> photoCount = const Value.absent(),
                Value<String?> summaryNote = const Value.absent(),
                Value<String> submittedAt = const Value.absent(),
                Value<String?> serverReportCode = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String?> lastSyncError = const Value.absent(),
                Value<String?> syncedAt = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PatrolReportsCompanion(
                id: id,
                patrolId: patrolId,
                technicianId: technicianId,
                technicianEmail: technicianEmail,
                technicianName: technicianName,
                routeCode: routeCode,
                patrolName: patrolName,
                initialNote: initialNote,
                referenceRouteName: referenceRouteName,
                startedAt: startedAt,
                endedAt: endedAt,
                activeDurationSec: activeDurationSec,
                totalDistanceM: totalDistanceM,
                gpsPointCount: gpsPointCount,
                photoCount: photoCount,
                summaryNote: summaryNote,
                submittedAt: submittedAt,
                serverReportCode: serverReportCode,
                syncStatus: syncStatus,
                lastSyncError: lastSyncError,
                syncedAt: syncedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String patrolId,
                required String technicianId,
                required String technicianEmail,
                required String technicianName,
                required String routeCode,
                required String patrolName,
                Value<String?> initialNote = const Value.absent(),
                Value<String?> referenceRouteName = const Value.absent(),
                required String startedAt,
                required String endedAt,
                Value<int> activeDurationSec = const Value.absent(),
                Value<double> totalDistanceM = const Value.absent(),
                Value<int> gpsPointCount = const Value.absent(),
                Value<int> photoCount = const Value.absent(),
                Value<String?> summaryNote = const Value.absent(),
                required String submittedAt,
                Value<String?> serverReportCode = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String?> lastSyncError = const Value.absent(),
                Value<String?> syncedAt = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PatrolReportsCompanion.insert(
                id: id,
                patrolId: patrolId,
                technicianId: technicianId,
                technicianEmail: technicianEmail,
                technicianName: technicianName,
                routeCode: routeCode,
                patrolName: patrolName,
                initialNote: initialNote,
                referenceRouteName: referenceRouteName,
                startedAt: startedAt,
                endedAt: endedAt,
                activeDurationSec: activeDurationSec,
                totalDistanceM: totalDistanceM,
                gpsPointCount: gpsPointCount,
                photoCount: photoCount,
                summaryNote: summaryNote,
                submittedAt: submittedAt,
                serverReportCode: serverReportCode,
                syncStatus: syncStatus,
                lastSyncError: lastSyncError,
                syncedAt: syncedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PatrolReportsTable, PatrolReportRow>(table),
                  $$PatrolReportsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({patrolId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (patrolId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.patrolId,
                                referencedTable: $$PatrolReportsTableReferences
                                    ._patrolIdTable(db),
                                referencedColumn: $$PatrolReportsTableReferences
                                    ._patrolIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PatrolReportsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PatrolReportsTable,
      PatrolReportRow,
      $$PatrolReportsTableFilterComposer,
      $$PatrolReportsTableOrderingComposer,
      $$PatrolReportsTableAnnotationComposer,
      $$PatrolReportsTableCreateCompanionBuilder,
      $$PatrolReportsTableUpdateCompanionBuilder,
      (PatrolReportRow, $$PatrolReportsTableReferences),
      PatrolReportRow,
      PrefetchHooks Function({bool patrolId})
    >;
typedef $$SyncOutboxTableCreateCompanionBuilder =
    SyncOutboxCompanion Function({
      required String id,
      required String entityType,
      required String entityId,
      required String patrolId,
      Value<int> retryCount,
      Value<String?> nextRetryAt,
      Value<String> status,
      Value<String?> lastError,
      required String createdAt,
      required String updatedAt,
      Value<int> rowid,
    });
typedef $$SyncOutboxTableUpdateCompanionBuilder =
    SyncOutboxCompanion Function({
      Value<String> id,
      Value<String> entityType,
      Value<String> entityId,
      Value<String> patrolId,
      Value<int> retryCount,
      Value<String?> nextRetryAt,
      Value<String> status,
      Value<String?> lastError,
      Value<String> createdAt,
      Value<String> updatedAt,
      Value<int> rowid,
    });

final class $$SyncOutboxTableReferences
    extends BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxRow> {
  $$SyncOutboxTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PatrolSessionsTable _patrolIdTable(_$AppDatabase db) => db
      .patrolSessions
      .createAlias('sync_outbox__patrol_id__patrol_sessions__id');

  $$PatrolSessionsTableProcessedTableManager get patrolId {
    final $_column = $_itemColumn<String>('patrol_id')!;

    final manager = $$PatrolSessionsTableTableManager(
      $_db,
      $_db.patrolSessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_patrolIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SyncOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PatrolSessionsTableFilterComposer get patrolId {
    final $$PatrolSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableFilterComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SyncOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PatrolSessionsTableOrderingComposer get patrolId {
    final $$PatrolSessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableOrderingComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SyncOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$PatrolSessionsTableAnnotationComposer get patrolId {
    final $$PatrolSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.patrolId,
      referencedTable: $db.patrolSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PatrolSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.patrolSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SyncOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOutboxTable,
          SyncOutboxRow,
          $$SyncOutboxTableFilterComposer,
          $$SyncOutboxTableOrderingComposer,
          $$SyncOutboxTableAnnotationComposer,
          $$SyncOutboxTableCreateCompanionBuilder,
          $$SyncOutboxTableUpdateCompanionBuilder,
          (SyncOutboxRow, $$SyncOutboxTableReferences),
          SyncOutboxRow,
          PrefetchHooks Function({bool patrolId})
        > {
  $$SyncOutboxTableTableManager(_$AppDatabase db, $SyncOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> patrolId = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<String?> nextRetryAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion(
                id: id,
                entityType: entityType,
                entityId: entityId,
                patrolId: patrolId,
                retryCount: retryCount,
                nextRetryAt: nextRetryAt,
                status: status,
                lastError: lastError,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String entityType,
                required String entityId,
                required String patrolId,
                Value<int> retryCount = const Value.absent(),
                Value<String?> nextRetryAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required String createdAt,
                required String updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion.insert(
                id: id,
                entityType: entityType,
                entityId: entityId,
                patrolId: patrolId,
                retryCount: retryCount,
                nextRetryAt: nextRetryAt,
                status: status,
                lastError: lastError,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncOutboxTable, SyncOutboxRow>(table),
                  $$SyncOutboxTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({patrolId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (patrolId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.patrolId,
                                referencedTable: $$SyncOutboxTableReferences
                                    ._patrolIdTable(db),
                                referencedColumn: $$SyncOutboxTableReferences
                                    ._patrolIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SyncOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOutboxTable,
      SyncOutboxRow,
      $$SyncOutboxTableFilterComposer,
      $$SyncOutboxTableOrderingComposer,
      $$SyncOutboxTableAnnotationComposer,
      $$SyncOutboxTableCreateCompanionBuilder,
      $$SyncOutboxTableUpdateCompanionBuilder,
      (SyncOutboxRow, $$SyncOutboxTableReferences),
      SyncOutboxRow,
      PrefetchHooks Function({bool patrolId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$TechnicianSessionsTableTableManager get technicianSessions =>
      $$TechnicianSessionsTableTableManager(_db, _db.technicianSessions);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
  $$ReferenceRoutesTableTableManager get referenceRoutes =>
      $$ReferenceRoutesTableTableManager(_db, _db.referenceRoutes);
  $$ReferenceWaypointsTableTableManager get referenceWaypoints =>
      $$ReferenceWaypointsTableTableManager(_db, _db.referenceWaypoints);
  $$PatrolSessionsTableTableManager get patrolSessions =>
      $$PatrolSessionsTableTableManager(_db, _db.patrolSessions);
  $$GpsPointsTableTableManager get gpsPoints =>
      $$GpsPointsTableTableManager(_db, _db.gpsPoints);
  $$PatrolPhotosTableTableManager get patrolPhotos =>
      $$PatrolPhotosTableTableManager(_db, _db.patrolPhotos);
  $$PatrolReportsTableTableManager get patrolReports =>
      $$PatrolReportsTableTableManager(_db, _db.patrolReports);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
}
