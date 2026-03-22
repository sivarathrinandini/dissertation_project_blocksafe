import 'package:url_launcher/url_launcher.dart'; // Import url_launcher package

// Function to open the full article URL in a browser
Future<void> openArticle(String articleUrl) async {
  if (await canLaunch(articleUrl)) {
    await launch(articleUrl);
  } else {
    throw 'Could not launch $articleUrl'; // Handle error if URL cannot be opened
  }
}
