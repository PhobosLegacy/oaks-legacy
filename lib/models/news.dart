class News {
  const News({required this.news, required this.date});

  final String news;
  final String date;

  News.fromJson(Map<String, dynamic> json)
      : news = json['body'],
        date = json['published_at'];
}
