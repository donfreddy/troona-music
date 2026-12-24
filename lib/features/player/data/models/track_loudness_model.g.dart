// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'track_loudness_model.dart';

// **************************************************************************
// _IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, invalid_use_of_protected_member, lines_longer_than_80_chars, constant_identifier_names, avoid_js_rounded_ints, no_leading_underscores_for_local_identifiers, require_trailing_commas, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_in_if_null_operators, library_private_types_in_public_api, prefer_const_constructors
// ignore_for_file: type=lint

extension GetTrackLoudnessModelCollection on Isar {
  IsarCollection<String, TrackLoudnessModel> get trackLoudnessModels =>
      this.collection();
}

final TrackLoudnessModelSchema = IsarGeneratedSchema(
  schema: IsarSchema(
    name: 'TrackLoudnessModel',
    idName: 'id',
    embedded: false,
    properties: [
      IsarPropertySchema(name: 'id', type: IsarType.string),
      IsarPropertySchema(name: 'size', type: IsarType.long),
      IsarPropertySchema(name: 'modifiedMs', type: IsarType.long),
      IsarPropertySchema(name: 'lufs', type: IsarType.double),
      IsarPropertySchema(name: 'analyzedAt', type: IsarType.dateTime),
    ],
    indexes: [],
  ),
  converter: IsarObjectConverter<String, TrackLoudnessModel>(
    serialize: serializeTrackLoudnessModel,
    deserialize: deserializeTrackLoudnessModel,
    deserializeProperty: deserializeTrackLoudnessModelProp,
  ),
  getEmbeddedSchemas: () => [],
);

@isarProtected
int serializeTrackLoudnessModel(IsarWriter writer, TrackLoudnessModel object) {
  IsarCore.writeString(writer, 1, object.id);
  IsarCore.writeLong(writer, 2, object.size);
  IsarCore.writeLong(writer, 3, object.modifiedMs ?? -9223372036854775808);
  IsarCore.writeDouble(writer, 4, object.lufs ?? double.nan);
  IsarCore.writeLong(
    writer,
    5,
    object.analyzedAt.toUtc().microsecondsSinceEpoch,
  );
  return Isar.fastHash(object.id);
}

@isarProtected
TrackLoudnessModel deserializeTrackLoudnessModel(IsarReader reader) {
  final object = TrackLoudnessModel();
  object.id = IsarCore.readString(reader, 1) ?? '';
  object.size = IsarCore.readLong(reader, 2);
  {
    final value = IsarCore.readLong(reader, 3);
    if (value == -9223372036854775808) {
      object.modifiedMs = null;
    } else {
      object.modifiedMs = value;
    }
  }
  {
    final value = IsarCore.readDouble(reader, 4);
    if (value.isNaN) {
      object.lufs = null;
    } else {
      object.lufs = value;
    }
  }
  {
    final value = IsarCore.readLong(reader, 5);
    if (value == -9223372036854775808) {
      object.analyzedAt = DateTime.fromMillisecondsSinceEpoch(
        0,
        isUtc: true,
      ).toLocal();
    } else {
      object.analyzedAt = DateTime.fromMicrosecondsSinceEpoch(
        value,
        isUtc: true,
      ).toLocal();
    }
  }
  return object;
}

@isarProtected
dynamic deserializeTrackLoudnessModelProp(IsarReader reader, int property) {
  switch (property) {
    case 1:
      return IsarCore.readString(reader, 1) ?? '';
    case 2:
      return IsarCore.readLong(reader, 2);
    case 3:
      {
        final value = IsarCore.readLong(reader, 3);
        if (value == -9223372036854775808) {
          return null;
        } else {
          return value;
        }
      }
    case 4:
      {
        final value = IsarCore.readDouble(reader, 4);
        if (value.isNaN) {
          return null;
        } else {
          return value;
        }
      }
    case 5:
      {
        final value = IsarCore.readLong(reader, 5);
        if (value == -9223372036854775808) {
          return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true).toLocal();
        } else {
          return DateTime.fromMicrosecondsSinceEpoch(
            value,
            isUtc: true,
          ).toLocal();
        }
      }
    default:
      throw ArgumentError('Unknown property: $property');
  }
}

sealed class _TrackLoudnessModelUpdate {
  bool call({
    required String id,
    int? size,
    int? modifiedMs,
    double? lufs,
    DateTime? analyzedAt,
  });
}

class _TrackLoudnessModelUpdateImpl implements _TrackLoudnessModelUpdate {
  const _TrackLoudnessModelUpdateImpl(this.collection);

  final IsarCollection<String, TrackLoudnessModel> collection;

  @override
  bool call({
    required String id,
    Object? size = ignore,
    Object? modifiedMs = ignore,
    Object? lufs = ignore,
    Object? analyzedAt = ignore,
  }) {
    return collection.updateProperties(
          [id],
          {
            if (size != ignore) 2: size as int?,
            if (modifiedMs != ignore) 3: modifiedMs as int?,
            if (lufs != ignore) 4: lufs as double?,
            if (analyzedAt != ignore) 5: analyzedAt as DateTime?,
          },
        ) >
        0;
  }
}

sealed class _TrackLoudnessModelUpdateAll {
  int call({
    required List<String> id,
    int? size,
    int? modifiedMs,
    double? lufs,
    DateTime? analyzedAt,
  });
}

class _TrackLoudnessModelUpdateAllImpl implements _TrackLoudnessModelUpdateAll {
  const _TrackLoudnessModelUpdateAllImpl(this.collection);

  final IsarCollection<String, TrackLoudnessModel> collection;

  @override
  int call({
    required List<String> id,
    Object? size = ignore,
    Object? modifiedMs = ignore,
    Object? lufs = ignore,
    Object? analyzedAt = ignore,
  }) {
    return collection.updateProperties(id, {
      if (size != ignore) 2: size as int?,
      if (modifiedMs != ignore) 3: modifiedMs as int?,
      if (lufs != ignore) 4: lufs as double?,
      if (analyzedAt != ignore) 5: analyzedAt as DateTime?,
    });
  }
}

extension TrackLoudnessModelUpdate
    on IsarCollection<String, TrackLoudnessModel> {
  _TrackLoudnessModelUpdate get update => _TrackLoudnessModelUpdateImpl(this);

  _TrackLoudnessModelUpdateAll get updateAll =>
      _TrackLoudnessModelUpdateAllImpl(this);
}

sealed class _TrackLoudnessModelQueryUpdate {
  int call({int? size, int? modifiedMs, double? lufs, DateTime? analyzedAt});
}

class _TrackLoudnessModelQueryUpdateImpl
    implements _TrackLoudnessModelQueryUpdate {
  const _TrackLoudnessModelQueryUpdateImpl(this.query, {this.limit});

  final IsarQuery<TrackLoudnessModel> query;
  final int? limit;

  @override
  int call({
    Object? size = ignore,
    Object? modifiedMs = ignore,
    Object? lufs = ignore,
    Object? analyzedAt = ignore,
  }) {
    return query.updateProperties(limit: limit, {
      if (size != ignore) 2: size as int?,
      if (modifiedMs != ignore) 3: modifiedMs as int?,
      if (lufs != ignore) 4: lufs as double?,
      if (analyzedAt != ignore) 5: analyzedAt as DateTime?,
    });
  }
}

extension TrackLoudnessModelQueryUpdate on IsarQuery<TrackLoudnessModel> {
  _TrackLoudnessModelQueryUpdate get updateFirst =>
      _TrackLoudnessModelQueryUpdateImpl(this, limit: 1);

  _TrackLoudnessModelQueryUpdate get updateAll =>
      _TrackLoudnessModelQueryUpdateImpl(this);
}

class _TrackLoudnessModelQueryBuilderUpdateImpl
    implements _TrackLoudnessModelQueryUpdate {
  const _TrackLoudnessModelQueryBuilderUpdateImpl(this.query, {this.limit});

  final QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QOperations> query;
  final int? limit;

  @override
  int call({
    Object? size = ignore,
    Object? modifiedMs = ignore,
    Object? lufs = ignore,
    Object? analyzedAt = ignore,
  }) {
    final q = query.build();
    try {
      return q.updateProperties(limit: limit, {
        if (size != ignore) 2: size as int?,
        if (modifiedMs != ignore) 3: modifiedMs as int?,
        if (lufs != ignore) 4: lufs as double?,
        if (analyzedAt != ignore) 5: analyzedAt as DateTime?,
      });
    } finally {
      q.close();
    }
  }
}

extension TrackLoudnessModelQueryBuilderUpdate
    on QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QOperations> {
  _TrackLoudnessModelQueryUpdate get updateFirst =>
      _TrackLoudnessModelQueryBuilderUpdateImpl(this, limit: 1);

  _TrackLoudnessModelQueryUpdate get updateAll =>
      _TrackLoudnessModelQueryBuilderUpdateImpl(this);
}

extension TrackLoudnessModelQueryFilter
    on QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QFilterCondition> {
  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        EqualCondition(property: 1, value: value, caseSensitive: caseSensitive),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idGreaterThan(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterCondition(
          property: 1,
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idGreaterThanOrEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterOrEqualCondition(
          property: 1,
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idLessThan(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        LessCondition(property: 1, value: value, caseSensitive: caseSensitive),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idLessThanOrEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        LessOrEqualCondition(
          property: 1,
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idBetween(String lower, String upper, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        BetweenCondition(
          property: 1,
          lower: lower,
          upper: upper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        StartsWithCondition(
          property: 1,
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        EndsWithCondition(
          property: 1,
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        ContainsCondition(
          property: 1,
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        MatchesCondition(
          property: 1,
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const EqualCondition(property: 1, value: ''),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  idIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const GreaterCondition(property: 1, value: ''),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  sizeEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        EqualCondition(property: 2, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  sizeGreaterThan(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterCondition(property: 2, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  sizeGreaterThanOrEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterOrEqualCondition(property: 2, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  sizeLessThan(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(LessCondition(property: 2, value: value));
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  sizeLessThanOrEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        LessOrEqualCondition(property: 2, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  sizeBetween(int lower, int upper) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        BetweenCondition(property: 2, lower: lower, upper: upper),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  modifiedMsIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const IsNullCondition(property: 3));
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  modifiedMsIsNotNull() {
    return QueryBuilder.apply(not(), (query) {
      return query.addFilterCondition(const IsNullCondition(property: 3));
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  modifiedMsEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        EqualCondition(property: 3, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  modifiedMsGreaterThan(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterCondition(property: 3, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  modifiedMsGreaterThanOrEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterOrEqualCondition(property: 3, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  modifiedMsLessThan(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(LessCondition(property: 3, value: value));
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  modifiedMsLessThanOrEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        LessOrEqualCondition(property: 3, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  modifiedMsBetween(int? lower, int? upper) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        BetweenCondition(property: 3, lower: lower, upper: upper),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  lufsIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const IsNullCondition(property: 4));
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  lufsIsNotNull() {
    return QueryBuilder.apply(not(), (query) {
      return query.addFilterCondition(const IsNullCondition(property: 4));
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  lufsEqualTo(double? value, {double epsilon = Filter.epsilon}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        EqualCondition(property: 4, value: value, epsilon: epsilon),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  lufsGreaterThan(double? value, {double epsilon = Filter.epsilon}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterCondition(property: 4, value: value, epsilon: epsilon),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  lufsGreaterThanOrEqualTo(double? value, {double epsilon = Filter.epsilon}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterOrEqualCondition(property: 4, value: value, epsilon: epsilon),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  lufsLessThan(double? value, {double epsilon = Filter.epsilon}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        LessCondition(property: 4, value: value, epsilon: epsilon),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  lufsLessThanOrEqualTo(double? value, {double epsilon = Filter.epsilon}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        LessOrEqualCondition(property: 4, value: value, epsilon: epsilon),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  lufsBetween(double? lower, double? upper, {double epsilon = Filter.epsilon}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        BetweenCondition(
          property: 4,
          lower: lower,
          upper: upper,

          epsilon: epsilon,
        ),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  analyzedAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        EqualCondition(property: 5, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  analyzedAtGreaterThan(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterCondition(property: 5, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  analyzedAtGreaterThanOrEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        GreaterOrEqualCondition(property: 5, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  analyzedAtLessThan(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(LessCondition(property: 5, value: value));
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  analyzedAtLessThanOrEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        LessOrEqualCondition(property: 5, value: value),
      );
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterFilterCondition>
  analyzedAtBetween(DateTime lower, DateTime upper) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        BetweenCondition(property: 5, lower: lower, upper: upper),
      );
    });
  }
}

extension TrackLoudnessModelQueryObject
    on QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QFilterCondition> {}

extension TrackLoudnessModelQuerySortBy
    on QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QSortBy> {
  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy> sortById({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(1, caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortByIdDesc({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(1, sort: Sort.desc, caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortBySize() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(2);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortBySizeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(2, sort: Sort.desc);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortByModifiedMs() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(3);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortByModifiedMsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(3, sort: Sort.desc);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortByLufs() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(4);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortByLufsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(4, sort: Sort.desc);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortByAnalyzedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(5);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  sortByAnalyzedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(5, sort: Sort.desc);
    });
  }
}

extension TrackLoudnessModelQuerySortThenBy
    on QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QSortThenBy> {
  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy> thenById({
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(1, caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenByIdDesc({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(1, sort: Sort.desc, caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenBySize() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(2);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenBySizeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(2, sort: Sort.desc);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenByModifiedMs() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(3);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenByModifiedMsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(3, sort: Sort.desc);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenByLufs() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(4);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenByLufsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(4, sort: Sort.desc);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenByAnalyzedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(5);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterSortBy>
  thenByAnalyzedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(5, sort: Sort.desc);
    });
  }
}

extension TrackLoudnessModelQueryWhereDistinct
    on QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QDistinct> {
  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterDistinct>
  distinctBySize() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(2);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterDistinct>
  distinctByModifiedMs() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(3);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterDistinct>
  distinctByLufs() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(4);
    });
  }

  QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QAfterDistinct>
  distinctByAnalyzedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(5);
    });
  }
}

extension TrackLoudnessModelQueryProperty1
    on QueryBuilder<TrackLoudnessModel, TrackLoudnessModel, QProperty> {
  QueryBuilder<TrackLoudnessModel, String, QAfterProperty> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(1);
    });
  }

  QueryBuilder<TrackLoudnessModel, int, QAfterProperty> sizeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(2);
    });
  }

  QueryBuilder<TrackLoudnessModel, int?, QAfterProperty> modifiedMsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(3);
    });
  }

  QueryBuilder<TrackLoudnessModel, double?, QAfterProperty> lufsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(4);
    });
  }

  QueryBuilder<TrackLoudnessModel, DateTime, QAfterProperty>
  analyzedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(5);
    });
  }
}

extension TrackLoudnessModelQueryProperty2<R>
    on QueryBuilder<TrackLoudnessModel, R, QAfterProperty> {
  QueryBuilder<TrackLoudnessModel, (R, String), QAfterProperty> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(1);
    });
  }

  QueryBuilder<TrackLoudnessModel, (R, int), QAfterProperty> sizeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(2);
    });
  }

  QueryBuilder<TrackLoudnessModel, (R, int?), QAfterProperty>
  modifiedMsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(3);
    });
  }

  QueryBuilder<TrackLoudnessModel, (R, double?), QAfterProperty>
  lufsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(4);
    });
  }

  QueryBuilder<TrackLoudnessModel, (R, DateTime), QAfterProperty>
  analyzedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(5);
    });
  }
}

extension TrackLoudnessModelQueryProperty3<R1, R2>
    on QueryBuilder<TrackLoudnessModel, (R1, R2), QAfterProperty> {
  QueryBuilder<TrackLoudnessModel, (R1, R2, String), QOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(1);
    });
  }

  QueryBuilder<TrackLoudnessModel, (R1, R2, int), QOperations> sizeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(2);
    });
  }

  QueryBuilder<TrackLoudnessModel, (R1, R2, int?), QOperations>
  modifiedMsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(3);
    });
  }

  QueryBuilder<TrackLoudnessModel, (R1, R2, double?), QOperations>
  lufsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(4);
    });
  }

  QueryBuilder<TrackLoudnessModel, (R1, R2, DateTime), QOperations>
  analyzedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addProperty(5);
    });
  }
}
