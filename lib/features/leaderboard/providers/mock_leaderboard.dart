import '../models/leaderboard.dart';

const _playlists = [
  ('새벽 두 시, 조용한 재즈', '달빛 레코드'),
  ('비 오는 날의 인디', '창가의 음악'),
  ('산책하기 좋은 오후', '작은 이어폰'),
  ('아침을 여는 어쿠스틱', '모닝 레코드'),
  ('노을과 함께 듣는 시티팝', '저녁 라디오'),
  ('이어폰 끼고 떠나는 밤 드라이브', '심야 도로'),
  ('조용히 집중하는 시간', '작업실 라디오'),
  ('한강을 걸으며 듣는 노래', '강변 스튜디오'),
  ('휴일 오후의 소울', '느린 주말'),
  ('포근한 겨울 피아노', '눈 내리는 방'),
  ('커피 한 잔과 보사노바', '커피 브레이크'),
  ('비행기 창가에서 듣는 음악', '창가 좌석'),
  ('집에 가는 버스 안에서', '마지막 정류장'),
  ('잠들기 전 로파이', '조용한 테이프'),
  ('시험 끝나고 듣는 신나는 팝', '오늘의 재생'),
  ('파도 소리와 어쿠스틱', '바닷가 라디오'),
  ('구름 많은 날의 R&B', '구름 레코드'),
  ('가볍게 달릴 때 듣는 음악', '한 바퀴 플레이리스트'),
  ('낯선 동네를 걷는 기분', '골목길 스튜디오'),
  ('하루를 마무리하는 기타', '저녁의 작은 방'),
];

List<RankedPlaylist> mockLeaderboard(LeaderboardPeriod period) {
  final start = switch (period) {
    LeaderboardPeriod.day => 0,
    LeaderboardPeriod.week => 7,
    LeaderboardPeriod.month => 14,
  };

  return List.generate(_playlists.length, (index) {
    final (name, channel) = _playlists[(start + index) % _playlists.length];
    return RankedPlaylist(rank: index + 1, name: name, channel: channel);
  }, growable: false);
}
