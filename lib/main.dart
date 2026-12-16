
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:local_audio_scan/local_audio_scan.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RemMusicApp());
}

const Color bg = Color(0xFF090909);
const Color panel = Color(0xFF171717);
const Color muted = Color(0xFF999999);
const Color accent = Colors.white;

class RemMusicApp extends StatelessWidget {
  const RemMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Rem MUSIC',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          surface: bg,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const MusicHomePage(),
    );
  }
}

class MusicHomePage extends StatefulWidget {
  const MusicHomePage({super.key});

  @override
  State<MusicHomePage> createState() => _MusicHomePageState();
}

class _MusicHomePageState extends State<MusicHomePage> {
  final LocalAudioScanner _scanner = LocalAudioScanner();
  final AudioPlayer _player = AudioPlayer();
  final Random _random = Random();

  List<AudioTrack> _tracks = [];
  final Set<String> _favorites = {};

  int _tabIndex = 0;
  int _currentIndex = -1;
  bool _loading = false;
  bool _shuffle = false;
  bool _repeat = false;
  String? _error;

  AudioTrack? get _currentTrack {
    if (_currentIndex < 0 || _currentIndex >= _tracks.length) {
      return null;
    }
    return _tracks[_currentIndex];
  }

  @override
  void initState() {
    super.initState();
    _player.playerStateStream.listen((_) {
      if (mounted) setState(() {});
    });
    _player.positionStream.listen((_) {
      if (mounted) setState(() {});
    });
    _player.durationStream.listen((_) {
      if (mounted) setState(() {});
    });
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        _nextTrack();
      }
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _scanMusic() async {
    if (_loading) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final permission = await _scanner.requestPermission();

      if (!permission) {
        throw Exception('Music permission was not granted.');
      }

      final result = await _scanner.scanTracks(
        filterJunkAudio: true,
        includeArtwork: true,
      );

      result.sort(
        (a, b) => a.title.toLowerCase().compareTo(
              b.title.toLowerCase(),
            ),
      );

      if (!mounted) return;

      setState(() {
        _tracks = result;
        if (_currentIndex >= _tracks.length) {
          _currentIndex = -1;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;

    try {
      final track = _tracks[index];

      setState(() {
        _currentIndex = index;
      });

      await _player.setFilePath(track.filePath);
      await _player.play();

      if (mounted) setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to play this track: $e')),
      );
    }
  }

  Future<void> _togglePlayback() async {
    if (_currentTrack == null) {
      if (_tracks.isNotEmpty) {
        await _playTrack(0);
      } else {
        await _scanMusic();
      }
      return;
    }

    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }

    if (mounted) setState(() {});
  }

  Future<void> _nextTrack() async {
    if (_tracks.isEmpty) return;

    int next;

    if (_shuffle && _tracks.length > 1) {
      do {
        next = _random.nextInt(_tracks.length);
      } while (next == _currentIndex);
    } else {
      next = (_currentIndex + 1) % _tracks.length;
    }

    await _playTrack(next);
  }

  Future<void> _previousTrack() async {
    if (_tracks.isEmpty) return;

    final position = _player.position;
    if (position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }

    final previous = _currentIndex <= 0
        ? _tracks.length - 1
        : _currentIndex - 1;

    await _playTrack(previous);
  }

  void _toggleFavorite(AudioTrack track) {
    setState(() {
      if (_favorites.contains(track.id)) {
        _favorites.remove(track.id);
      } else {
        _favorites.add(track.id);
      }
    });
  }

  Future<void> _openFullPlayer() async {
    if (_currentTrack == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenPlayer(
          player: _player,
          tracks: _tracks,
          getCurrentIndex: () => _currentIndex,
          isFavorite: (track) => _favorites.contains(track.id),
          onFavorite: _toggleFavorite,
          onNext: _nextTrack,
          onPrevious: _previousTrack,
          onPlayTrack: _playTrack,
          shuffle: _shuffle,
          onShuffleChanged: (value) {
            setState(() => _shuffle = value);
          },
          repeat: _repeat,
          onRepeatChanged: (value) {
            setState(() => _repeat = value);
          },
        ),
      ),
    );

    if (mounted) setState(() {});
  }

  String _formatDuration(int milliseconds) {
    final duration = Duration(milliseconds: milliseconds);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Widget _artwork(AudioTrack track, {double size = 52}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: track.artwork != null
          ? Image.memory(
              track.artwork!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _artPlaceholder(size),
            )
          : _artPlaceholder(size),
    );
  }

  Widget _artPlaceholder(double size) {
    return Container(
      width: size,
      height: size,
      color: panel,
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        color: Colors.white70,
        size: size * 0.48,
      ),
    );
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(color: muted, fontSize: 13),
          ),
        ],
      ],
    );
  }

  Widget _trackTile(AudioTrack track, int index) {
    final isCurrent = _currentIndex == index;
    final isFavorite = _favorites.contains(track.id);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 3,
      ),
      leading: _artwork(track),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: isCurrent ? Colors.white : Colors.white,
        ),
      ),
      subtitle: Text(
        track.artist,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: muted, fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: () => _toggleFavorite(track),
            icon: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              color: isFavorite ? Colors.white : muted,
              size: 20,
            ),
          ),
          if (isCurrent && _player.playing)
            const Icon(Icons.equalizer_rounded, color: Colors.white)
          else
            Text(
              _formatDuration(track.duration),
              style: const TextStyle(color: muted, fontSize: 11),
            ),
        ],
      ),
      onTap: () => _playTrack(index),
    );
  }

  Widget _homePage() {
    final recent = _tracks.take(5).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'YOUR SOUND.',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const Text(
                'YOUR SPACE.',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  color: muted,
                ),
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'REM MUSIC',
                      style: TextStyle(
                        fontSize: 12,
                        color: muted,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 9),
                    const Text(
                      'Music is your own world.',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Your music. Your mood. Your space.',
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _loading ? null : _scanMusic,
                      icon: _loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.library_music_rounded),
                      label: Text(_loading ? 'SCANNING...' : 'SCAN MY PHONE'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _sectionTitle(
            'Recently added',
            subtitle: '${_tracks.length} songs on your device',
          ),
        ),
        const SizedBox(height: 10),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (recent.isEmpty)
          _emptyState(
            Icons.headphones_rounded,
            'No music found yet',
            'Scan your phone to find your music.',
          )
        else
          ...recent.map((track) {
            final index = _tracks.indexOf(track);
            return _trackTile(track, index);
          }),
      ],
    );
  }

  Widget _libraryPage() {
    final favoriteTracks = _tracks
        .where((track) => _favorites.contains(track.id))
        .toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: Text(
            'Your Library',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.phone_android_rounded, size: 34),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'My Phone',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${_tracks.length} songs',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _loading ? null : _scanMusic,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 26),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'MY PHONE MUSIC',
            style: TextStyle(
              color: muted,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.8,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_tracks.isEmpty)
          _emptyState(
            Icons.music_note_rounded,
            'Your phone library is empty',
            'Tap refresh or scan your phone.',
          )
        else
          ..._tracks.asMap().entries.map(
                (entry) => _trackTile(entry.value, entry.key),
              ),
        const SizedBox(height: 25),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'FAVORITES',
            style: TextStyle(
              color: muted,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.8,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (favoriteTracks.isEmpty)
          _emptyState(
            Icons.favorite_border_rounded,
            'No favorites yet',
            'Tap the heart icon on a song to save it.',
          )
        else
          ...favoriteTracks.map((track) {
            final index = _tracks.indexOf(track);
            return _trackTile(track, index);
          }),
      ],
    );
  }

  Widget _settingsPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 10),
        const Text(
          'Settings',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 25),
        _settingTile(
          Icons.equalizer_rounded,
          'Equalizer',
          'Audio settings',
          () => _showEqualizerInfo(),
        ),
        _settingTile(
          Icons.lyrics_rounded,
          'Lyrics',
          'Lyrics display',
          () => _showLyricsInfo(),
        ),
        _settingTile(
          Icons.info_outline_rounded,
          'About Rem MUSIC',
          'Version 1.0.0',
          () {
            showAboutDialog(
              context: context,
              applicationName: 'Rem MUSIC',
              applicationVersion: '1.0.0',
              applicationLegalese: 'Your music. Your space.',
            );
          },
        ),
      ],
    );
  }

  Widget _settingTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 7),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: muted, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: muted),
      onTap: onTap,
    );
  }

  void _showLyricsInfo() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: panel,
      builder: (_) => const Padding(
        padding: EdgeInsets.all(25),
        child: SizedBox(
          height: 150,
          child: Column(
            children: [
              Icon(Icons.lyrics_rounded, size: 32),
              SizedBox(height: 12),
              Text(
                'Lyrics',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Lyrics display will be connected in a future update.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEqualizerInfo() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: panel,
      builder: (_) => const Padding(
        padding: EdgeInsets.all(25),
        child: SizedBox(
          height: 150,
          child: Column(
            children: [
              Icon(Icons.equalizer_rounded, size: 32),
              SizedBox(height: 12),
              Text(
                'Equalizer',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Equalizer controls will be connected in a future update.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 25),
      child: Column(
        children: [
          Icon(icon, size: 38, color: muted),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, fontSize: 12),
  
