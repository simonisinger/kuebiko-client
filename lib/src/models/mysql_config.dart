/// The database, for servers that are started without one in their environment.
class MysqlConfig {
  final String host;
  final int port;
  final String username;
  final String password;
  final String database;

  MysqlConfig({required this.host, required this.port, required this.username, required this.password, required this.database});

  Map<String, dynamic> toJson() => {
    'host': host,
    'port': port,
    'database': database,
    'username': username,
    'password': password
  };
}
