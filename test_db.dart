import 'dart:developer';
import 'package:postgres/postgres.dart';

void main() async {
  final connection = PostgreSQLConnection(
    '127.0.0.1',
    5432,
    'dms',
    username: 'dmsuser',
    password: 'dmsuserpwd',
    useSSL: false,
  );

  log('--- DB Connection Test ---');
  log('Target: 127.0.0.1:5432');

  try {
    await connection.open();
    log('SUCCESS: Connected to PostgreSQL!');
    await connection.close();
  } catch (e) {
    log('FAILED: Could not connect.');
    log('Error: $e');
  }
}
