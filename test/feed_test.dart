import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/feed/feed_screen.dart';
import 'package:easy_chat/features/feed/feed_service.dart';
import 'package:easy_chat/features/feed/post_create_screen.dart';
import 'package:easy_chat/models/social_post.dart';

void main() {
  testWidgets('le fil affiche les publications fictives', (tester) async {
    final service = FeedService.withFallback(SampleData.posts);

    await tester.pumpWidget(
      MaterialApp(home: FeedScreen(feedService: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('EasyChat'), findsOneWidget);
    expect(find.text(SampleData.posts.first.originalText), findsWidgets);
    expect(find.text(SampleData.posts.last.originalText), findsWidgets);
    expect(find.text('Traduction'), findsWidgets);
    expect(find.byIcon(Icons.play_circle_outline_rounded), findsOneWidget);
  });

  testWidgets('le fil bascule la langue d’affichage en local', (tester) async {
    final service = FeedService.withFallback(SampleData.posts);

    await tester.pumpWidget(
      MaterialApp(home: FeedScreen(feedService: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text(SampleData.posts.first.translatedText!), findsNothing);

    await tester.tap(find.byType(DropdownButtonFormField<AppLanguage>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    expect(find.text(SampleData.posts.first.translatedText!), findsOneWidget);
  });

  testWidgets(
    'le fil lit la traduction avec la voix de la langue du téléphone',
    (tester) async {
      final service = FeedService.withFallback(SampleData.posts);
      final spoken = <({String text, AppLanguage lang})>[];

      await tester.pumpWidget(
        MaterialApp(
          home: FeedScreen(
            feedService: service,
            onSpeak: (text, lang) async {
              spoken.add((text: text, lang: lang));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final playButton = find.byIcon(Icons.play_circle_outline_rounded);
      await tester.drag(find.byType(ListView), const Offset(0, -220));
      await tester.pumpAndSettle();
      await tester.ensureVisible(playButton);
      await tester.tap(playButton);
      await tester.pump();

      final voicePost = SampleData.posts.last;
      expect(spoken.single.text, voicePost.translatedText);
      expect(spoken.single.lang, AppLanguage.fr);
    },
  );

  test('likeCount reflète le nombre de mentions j’aime', () {
    final withoutLikes = SampleData.posts.first;
    final withLikes = SampleData.posts.last;

    expect(withoutLikes.likeCount, 0);
    expect(withLikes.likeCount, 2);
    expect(withLikes.likedBy, contains(SampleData.me.id));
  });

  testWidgets('la création de post valide le texte vide', (tester) async {
    final service = FeedService.withFallback(SampleData.posts);

    await tester.pumpWidget(
      MaterialApp(home: PostCreateScreen(feedService: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Publier'));
    await tester.pumpAndSettle();

    expect(
      find.text('Écrivez quelque chose avant de publier.'),
      findsOneWidget,
    );
    expect(find.byType(PostCreateScreen), findsOneWidget);
  });

  testWidgets('la transcription vocale initiale est préremplie', (
    tester,
  ) async {
    const transcript = 'Bonjour depuis le micro';
    final service = FeedService.withFallback(const <SocialPost>[]);

    await tester.pumpWidget(
      MaterialApp(
        home: PostCreateScreen(
          initialVoiceTranscript: transcript,
          feedService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(transcript), findsOneWidget);
  });
}
