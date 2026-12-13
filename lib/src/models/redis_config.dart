class RedisConfig {
  final String host;
  final int port;
  final String? password;
  final int database;

  RedisConfig({required this.host, this.port = 6379, this.password, this.database = 0});

  Map<String, dynamic> toJson() => {
    'host': host,
    'port': port,
    if (password != null && password!.isNotEmpty) 'password': password,
    'database': database
  };
}
