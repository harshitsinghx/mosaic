/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:serverpod/serverpod.dart' as _is;

abstract class UndoneGesture
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  UndoneGesture._({
    this.id,
    required this.roomId,
    required this.participantId,
    required this.gestureId,
    DateTime? undoneAt,
  }) : undoneAt = undoneAt ?? DateTime.now();

  factory UndoneGesture({
    int? id,
    required int roomId,
    required int participantId,
    required String gestureId,
    DateTime? undoneAt,
  }) = _UndoneGestureImpl;

  factory UndoneGesture.fromJson(Map<String, dynamic> jsonSerialization) {
    return UndoneGesture(
      id: jsonSerialization['id'] as int?,
      roomId: jsonSerialization['roomId'] as int,
      participantId: jsonSerialization['participantId'] as int,
      gestureId: jsonSerialization['gestureId'] as String,
      undoneAt: jsonSerialization['undoneAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['undoneAt']),
    );
  }

  static final t = UndoneGestureTable();

  static const db = UndoneGestureRepository._();

  @override
  int? id;

  int roomId;

  int participantId;

  String gestureId;

  DateTime undoneAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [UndoneGesture]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  UndoneGesture copyWith({
    int? id,
    int? roomId,
    int? participantId,
    String? gestureId,
    DateTime? undoneAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UndoneGesture',
      if (id != null) 'id': id,
      'roomId': roomId,
      'participantId': participantId,
      'gestureId': gestureId,
      'undoneAt': undoneAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static UndoneGestureInclude include() {
    return UndoneGestureInclude._();
  }

  static UndoneGestureIncludeList includeList({
    _is.WhereExpressionBuilder<UndoneGestureTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UndoneGestureTable>? orderBy,
    _is.OrderByListBuilder<UndoneGestureTable>? orderByList,
    UndoneGestureInclude? include,
  }) {
    return UndoneGestureIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UndoneGesture.t),
      orderByList: orderByList?.call(UndoneGesture.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndoneGestureImpl extends UndoneGesture {
  _UndoneGestureImpl({
    int? id,
    required int roomId,
    required int participantId,
    required String gestureId,
    DateTime? undoneAt,
  }) : super._(
         id: id,
         roomId: roomId,
         participantId: participantId,
         gestureId: gestureId,
         undoneAt: undoneAt,
       );

  /// Returns a shallow copy of this [UndoneGesture]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  UndoneGesture copyWith({
    Object? id = _Undefined,
    int? roomId,
    int? participantId,
    String? gestureId,
    DateTime? undoneAt,
  }) {
    return UndoneGesture(
      id: id is int? ? id : this.id,
      roomId: roomId ?? this.roomId,
      participantId: participantId ?? this.participantId,
      gestureId: gestureId ?? this.gestureId,
      undoneAt: undoneAt ?? this.undoneAt,
    );
  }
}

class UndoneGestureUpdateTable extends _is.UpdateTable<UndoneGestureTable> {
  UndoneGestureUpdateTable(super.table);

  _is.ColumnValue<int, int> roomId(int value) => _is.ColumnValue(
    table.roomId,
    value,
  );

  _is.ColumnValue<int, int> participantId(int value) => _is.ColumnValue(
    table.participantId,
    value,
  );

  _is.ColumnValue<String, String> gestureId(String value) => _is.ColumnValue(
    table.gestureId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> undoneAt(DateTime value) =>
      _is.ColumnValue(
        table.undoneAt,
        value,
      );
}

class UndoneGestureTable extends _is.Table<int?> {
  UndoneGestureTable({super.tableRelation})
    : super(tableName: 'undone_gesture') {
    updateTable = UndoneGestureUpdateTable(this);
    roomId = _is.ColumnInt(
      'roomId',
      this,
    );
    participantId = _is.ColumnInt(
      'participantId',
      this,
    );
    gestureId = _is.ColumnString(
      'gestureId',
      this,
    );
    undoneAt = _is.ColumnDateTime(
      'undoneAt',
      this,
      hasDefault: true,
    );
  }

  late final UndoneGestureUpdateTable updateTable;

  late final _is.ColumnInt roomId;

  late final _is.ColumnInt participantId;

  late final _is.ColumnString gestureId;

  late final _is.ColumnDateTime undoneAt;

  @override
  List<_is.Column> get columns => [
    id,
    roomId,
    participantId,
    gestureId,
    undoneAt,
  ];
}

class UndoneGestureInclude extends _is.IncludeObject {
  UndoneGestureInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => UndoneGesture.t;
}

class UndoneGestureIncludeList extends _is.IncludeList {
  UndoneGestureIncludeList._({
    _is.WhereExpressionBuilder<UndoneGestureTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(UndoneGesture.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => UndoneGesture.t;
}

class UndoneGestureRepository {
  const UndoneGestureRepository._();

  /// Returns a list of [UndoneGesture]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<UndoneGesture>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UndoneGestureTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UndoneGestureTable>? orderBy,
    _is.OrderByListBuilder<UndoneGestureTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<UndoneGesture>(
      where: where?.call(UndoneGesture.t),
      orderBy: orderBy?.call(UndoneGesture.t),
      orderByList: orderByList?.call(UndoneGesture.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [UndoneGesture]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `UndoneGesture.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<UndoneGesture>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UndoneGestureTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UndoneGestureTable>? orderBy,
    _is.OrderByListBuilder<UndoneGestureTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<UndoneGesture>(
      where: where?.call(UndoneGesture.t),
      orderBy: orderBy?.call(UndoneGesture.t),
      orderByList: orderByList?.call(UndoneGesture.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [UndoneGesture] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<UndoneGesture?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UndoneGestureTable>? where,
    int? offset,
    _is.OrderByBuilder<UndoneGestureTable>? orderBy,
    _is.OrderByListBuilder<UndoneGestureTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<UndoneGesture>(
      where: where?.call(UndoneGesture.t),
      orderBy: orderBy?.call(UndoneGesture.t),
      orderByList: orderByList?.call(UndoneGesture.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [UndoneGesture] by its [id] or null if no such row exists.
  Future<UndoneGesture?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<UndoneGesture>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [UndoneGesture]s in the list and returns the inserted rows.
  ///
  /// The returned [UndoneGesture]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UndoneGesture>> insert(
    _is.DatabaseSession session,
    List<UndoneGesture> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<UndoneGesture>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [UndoneGesture] and returns the inserted row.
  ///
  /// The returned [UndoneGesture] will have its `id` field set.
  Future<UndoneGesture> insertRow(
    _is.DatabaseSession session,
    UndoneGesture row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<UndoneGesture>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [UndoneGesture]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [UndoneGesture]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UndoneGesture>> upsert(
    _is.DatabaseSession session,
    List<UndoneGesture> rows, {
    required _is.ColumnSelections<UndoneGestureTable> conflictColumns,
    _is.ColumnSelections<UndoneGestureTable>? updateColumns,
    _is.WhereExpressionBuilder<UndoneGestureTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<UndoneGesture>(
      rows,
      conflictColumns: conflictColumns(UndoneGesture.t),
      updateColumns: updateColumns?.call(UndoneGesture.t),
      updateWhere: updateWhere?.call(UndoneGesture.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [UndoneGesture] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [UndoneGesture] will have its `id` field set.
  Future<UndoneGesture?> upsertRow(
    _is.DatabaseSession session,
    UndoneGesture row, {
    required _is.ColumnSelections<UndoneGestureTable> conflictColumns,
    _is.ColumnSelections<UndoneGestureTable>? updateColumns,
    _is.WhereExpressionBuilder<UndoneGestureTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<UndoneGesture>(
      row,
      conflictColumns: conflictColumns(UndoneGesture.t),
      updateColumns: updateColumns?.call(UndoneGesture.t),
      updateWhere: updateWhere?.call(UndoneGesture.t),
      transaction: transaction,
    );
  }

  /// Updates all [UndoneGesture]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UndoneGesture>> update(
    _is.DatabaseSession session,
    List<UndoneGesture> rows, {
    _is.ColumnSelections<UndoneGestureTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<UndoneGesture>(
      rows,
      columns: columns?.call(UndoneGesture.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [UndoneGesture]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<UndoneGesture> updateRow(
    _is.DatabaseSession session,
    UndoneGesture row, {
    _is.ColumnSelections<UndoneGestureTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<UndoneGesture>(
      row,
      columns: columns?.call(UndoneGesture.t),
      transaction: transaction,
    );
  }

  /// Updates a single [UndoneGesture] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<UndoneGesture?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<UndoneGestureUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<UndoneGesture>(
      id,
      columnValues: columnValues(UndoneGesture.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [UndoneGesture]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UndoneGesture>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<UndoneGestureUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<UndoneGestureTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UndoneGestureTable>? orderBy,
    _is.OrderByListBuilder<UndoneGestureTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<UndoneGesture>(
      columnValues: columnValues(UndoneGesture.t.updateTable),
      where: where(UndoneGesture.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UndoneGesture.t),
      orderByList: orderByList?.call(UndoneGesture.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [UndoneGesture]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UndoneGesture>> delete(
    _is.DatabaseSession session,
    List<UndoneGesture> rows, {
    _is.OrderByBuilder<UndoneGestureTable>? orderBy,
    _is.OrderByListBuilder<UndoneGestureTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<UndoneGesture>(
      rows,
      orderBy: orderBy?.call(UndoneGesture.t),
      orderByList: orderByList?.call(UndoneGesture.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [UndoneGesture].
  Future<UndoneGesture> deleteRow(
    _is.DatabaseSession session,
    UndoneGesture row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<UndoneGesture>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UndoneGesture>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UndoneGestureTable> where,
    _is.OrderByBuilder<UndoneGestureTable>? orderBy,
    _is.OrderByListBuilder<UndoneGestureTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<UndoneGesture>(
      where: where(UndoneGesture.t),
      orderBy: orderBy?.call(UndoneGesture.t),
      orderByList: orderByList?.call(UndoneGesture.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UndoneGestureTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<UndoneGesture>(
      where: where?.call(UndoneGesture.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [UndoneGesture] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UndoneGestureTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<UndoneGesture>(
      where: where(UndoneGesture.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
