import 'dart:convert';
import 'package:http/http.dart' as http;

class NewsService {
  final String _apiKey = '93bdb0edcb9d43858ce7da2d3b085123'; // Your API Key
  final String _baseUrl = 'https://newsapi.org/v2/top-headlines';

  Future<List<Article>> getNews() async {
    final response = await http.get(
      Uri.parse('$_baseUrl?country=us&apiKey=$_apiKey'),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final List<dynamic> articles = data['articles'];
      return articles.map((articleJson) => Article.fromJson(articleJson)).toList();
    } else {
      throw Exception('Failed to load news');
    }
  }
}

class Article {
  final String title;
  final String description;
  final String source;
  final String imageUrl;
  final String articleUrl; // URL of the full article

  Article({
    required this.title,
    required this.description,
    required this.source,
    required this.imageUrl,
    required this.articleUrl,
  });

  factory Article.fromJson(Map<String, dynamic> json) {
    return Article(
      title: json['title'] ?? 'No title',
      description: json['description'] ?? 'No description',
      source: json['source']['name'] ?? 'Unknown source',
      imageUrl: json['urlToImage'] ?? '', // Add image URL here
      articleUrl: json['url'] ?? '', // Add the URL of the full article
    );
  }
}
