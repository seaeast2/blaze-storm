# Blaze Storm · Dumlet Studio

## 편집과 실행

이 프로젝트는 Studio 3D 플레이어와 Dumlet 컴파일러를 사용한다. 현재 개발 PC에서는 다음 명령으로 연다.

```bash
cd ~/works/caanoo-projects/blaze-storm-dumlet
dumlet-studio editor .
```

런처가 프로젝트 루트의 `project.godot`를 지원하지 않는 구버전이면 `make editor`를 사용한다. 빌드 도구 기본 경로는 `~/works/caanoo`다. 다른 경로라면 에디터를 열기 전에 `STUDIO` 환경 변수를 지정한다. 새로 복제한 Studio 소스에서는 먼저 Studio 저장소에서 `make studio-players`를 실행해 블렌딩을 지원하는 PC와 ARM 플레이어를 준비한다.

- **F5**로 타이틀부터 실행한다. **F6**은 열린 레벨 또는 배경 씬에 해당하는 스테이지로 바로 진입한다. 변경한 스크립트와 씬을 저장한 뒤 실행한다.
- 게임은 별도 SDL 창에서 실행된다. 방향키로 이동하고 Z 또는 Enter로 사격과 확인, R로 주무기 전환, X로 록온, C로 노바, I로 정밀 이동, Esc로 일시정지, Q로 종료한다.
- 터미널에서는 `make run`, `make level-run STAGE=3`을 사용한다. 빌드 실패 원인은 Godot 출력 또는 `make pc`에서 확인한다. PC 창은 기본 3배(960×720)로 표시하며 `SDL12COMPAT_WINDOW_SCALING=2 make run`으로 2배로 열 수 있다. PC는 GLES 1.1을 먼저 요청하며 `STUDIO_CPU=1 make run`으로 소프트웨어 렌더러를 선택할 수 있다.

## 언어와 진행

처음 실행하면 한국어로 표시한다. 타이틀 또는 일시정지 화면에서 방향키 좌우로 한국어와 영어를 전환하면 선택이 `blaze.cfg`에 저장된다. [구역 사이 무전](previews/briefings.png)은 다음 목적지에 맞춰 7초 동안 표시하며 A(PC에서는 Z 또는 Enter)로 바로 출격한다. 엔딩도 [한국어](previews/ending_ko.png)와 [영어](previews/ending_en.png)를 지원한다.

목숨은 3개로 시작하고 다음 구역으로 이어진다. + 아이템은 목숨을 하나 보충하며 최대 3개까지 보유한다. 게임 오버가 되면 3초 후 타이틀로 돌아가며 새 게임은 첫 구역부터 시작한다.

한국어 번역은 `assets/localization.json`에서 편집한다. 새 글자를 추가하면 Pillow 환경에서 `python3 tools/localize.py /path/to/NanumGothic.ttf`로 `assets/font12.bin`을 갱신한다. [나눔고딕 글꼴 고지](KO-FONT-LICENSE.txt)를 두 배포 패키지에 포함한다.

## 배경음악

| 곡 | 재생 구간 | BPM |
| --- | --- | --- |
| [Afterburn](assets/music/afterburn.ogg) | 타이틀, 인트로, 바다, 높은 하늘, 스테이지 클리어 | 136 |
| [Neon Relay](assets/music/neon_relay.ogg) | 도시, 폐허 도시 | 148 |
| [Sandglass](assets/music/sandglass.ogg) | 사막, 용암지대 | 122 |
| [Drift Signal](assets/music/drift_signal.ogg) | 숲, 우주, 엔딩, 결과 화면 | 128 |
| [Critical Mass](assets/music/critical_mass.ogg) | 보스전 | 166 |

`scripts/music.dum`의 `mapMusic`은 맵 번호 순서대로 `project.json`의 `music` 배열에서 0부터 시작하는 곡 번호를 고른다. 보스 경고가 울리면 음량을 낮추고 전투가 시작되면 보스곡으로 바꾼다. 일시정지 때는 소리를 줄여 멈추고 재개할 때 같은 위치에서 이어 간다.

곡을 바꾸려면 22,050Hz 모노 Ogg Vorbis 파일을 `assets/music/`에 넣고 `project.json`의 경로를 수정한다. 빌드할 때 PC, SD, Dumlet Link용 파일에 같은 음원을 포함한다. 최대 8곡이며 디코딩한 8비트 PCM 합계가 8MiB 이하여야 한다. 카누에서는 Tremor, PC에서는 `libsndfile1:i386`을 사용한다.

곡을 새로 렌더링하려면 `tools/score.py`의 악보와 악기 설정을 편집하고 `python3 tools/score.py`를 실행한다. 이 명령은 5곡을 모두 덮어쓴다. libvorbis 인코더가 있는 FFmpeg를 사용하며 `FFMPEG` 환경 변수로 실행 파일 경로를 지정할 수 있다. 일반 게임 빌드에는 FFmpeg가 필요 없다.

## 카누 실기 성능

`project.json`의 `caanoo_gles`를 켜면 카누에서 GLES 1.1을 요청한다. 배경은 정점 버퍼에 올리고 기체는 묶어서 그린다. GLES 초기화에 실패하면 CPU로 처리한다. 다른 프로젝트의 기본 설정은 그대로 유지된다.

- `blaze.dum`은 사용 중인 마지막 슬롯까지만 탄환과 불꽃을 순회한다. 적탄은 첫 빈 슬롯부터 채우고 아군 탄환은 화면에 진입한 적을 대상으로 원래 순서대로 충돌을 검사한다. 적탄 236개, 아군 탄환 112개, 불꽃 96개까지 표시한다.
- `scripts/units.dum`의 제네릭 `Slots<T>`에 객체를 넣을 때는 `put`, 지울 때는 `remove`를 호출한다. 순회 범위는 `end`로 관리한다.
- 도시의 빌딩과 고가도로, 숲의 작은 나무와 그림자는 지형 텍스처에 그려 넣는다. 폐허 도시에서는 바다 위에 기울어진 건물 7채를 배치한다. `tools/bake_scenery.gd`에 `-- --city`, `-- --ruins`, `-- --forest`, `-- --briefings` 중 하나를 전달하면 해당 배경만 다시 생성한다. 구역 사이 삽화를 포함해 DUV1 표면 61개와 텍스처 16개를 사용한다.
- 카누의 DSP 출력은 22,050Hz, 16비트 스테레오다. 원본 모노 음원을 양쪽 채널로 내보낸다. 1초 이상 재생할 데이터가 쌓이면 디코더가 잠시 쉬어 게임에 CPU 시간을 돌려준다.

### 실기 측정 기록

카누 MagicEyes VR3520F, GLES 1.1, 320×240, 기본 화질로 측정했다. Dumlet Link로 진단판을 실행해 각 맵을 번호에 해당하는 난이도에서 시작하고 이동 없이 사격을 유지했다. 120틱 중 처음 20틱을 제외하고 나머지 100틱의 시간을 쟀다. 진단판에서는 전격 즉사 처리를 생략하고 우주 121틱에 보스를 불렀다. 일반판은 원래 피격 규칙과 보스 출현 시간을 사용한다.

| 구간 | 표시 프레임 | 경과 시간(ms) | 평균 FPS | 틱 간격 95백분위(ms) |
| --- | ---: | ---: | ---: | ---: |
| 바다 | 100 | 4,989 | 20.0 | 60 |
| 도시 | 100 | 5,000 | 20.0 | 60 |
| 사막 | 100 | 5,000 | 20.0 | 60 |
| 폐허 도시 | 100 | 5,000 | 20.0 | 60 |
| 숲 | 92 | 5,010 | 18.4 | 68 |
| 용암지대 | 100 | 5,000 | 20.0 | 60 |
| 높은 하늘 | 98 | 4,991 | 19.6 | 60 |
| 우주 | 100 | 5,000 | 20.0 | 60 |
| 우주 보스전 도입부 | 96 | 5,000 | 19.2 | 60 |

900틱 동안 886프레임을 표시했다. 총 44.99초, 평균 19.7fps다. 부하가 높아지면 입력과 판정은 유지한 채 그리기만 한 번씩 건너뛴다. 같은 도시 시작 구간에서 최적화 전 CPU로 80프레임에 8.981초, GLES만 켰을 때 5.600초가 걸렸다. 이 수치는 각 맵의 시작 구간에서 얻었으며 후반 탄막 밀도에 따라 달라질 수 있다.

## Dumlet 구현 살펴보기

이 프로젝트의 플레이 규칙과 화면 연출은 Dumlet에서 실행한다. F6 또는 `make level-run STAGE=3`으로 사막을 열면 전차의 고정 좌표와 회전 포탑을 바로 확인할 수 있다.

- **ARC**는 `project.json`의 `"arc": true`로 켠다. Studio 빌드 도구가 컴파일러에 `-r`과 표준 라이브러리 경로를 전달하고 PC와 카누 플레이어가 `!arc_v2` 헤더에 맞춰 게임 VM을 연다. `blaze.dum`은 `import refcnt;`로 시작하고 32틱마다 `clearmem()`을 호출한다. 처음 소스에서 빌드할 때는 ARC를 지원하는 Studio 저장소에서 `make studio-players`를 먼저 실행한다.
- **제네릭** 예제는 `scripts/units.dum`의 `Slots<T>`다. 미사일은 최대 8개를 관리하며 전차는 전체 적 22개의 슬롯 번호를 공유한다. 각 슬롯은 활성 객체만 참조한다.
- **local** 예제는 `scripts/combat.dum`의 `launchMissile()`과 `destroyMissile()`이다. 생성 함수가 끝나도 슬롯에서 참조하는 미사일은 유지된다. 파괴할 때는 슬롯을 먼저 비우고 지역 참조로 폭발 위치를 읽는다. 함수가 끝나 마지막 참조를 놓으면 다음 수거 때 해제된다.
- **클래스와 메서드**는 `scripts/ground.dum`의 `GroundTank`에서 확인한다. 차체의 월드 좌표와 카메라로 계산한 화면 위치를 분리했다. 포탑이 플레이어를 조준하면 포구에서 발사한다. 기체는 전차 위를 지나갈 수 있다.

## 레벨 만들기

`levels/stage_001.tscn`부터 `stage_008.tscn`까지 열어 3D 뷰에서 위쪽 시점(숫자패드 7)을 선택한다. X가 화면 오른쪽, Z가 아래다. Y는 0을 유지한다. 배경은 기준 카메라에서의 배치 참고용이며 플레이할 때 시차가 생긴다.

| 선택할 노드 | 변경 항목 |
| --- | --- |
| 레벨 루트 | Stage ID와 화면에 나타날 Stage Title. 제목은 영문 등 출력 가능한 ASCII 39자까지 |
| Player | 시작 위치 |
| WaveA, WaveB, WaveC | 기동 시작 위치, Enemy 기종, Wave 번호, Count, HP. 같은 번호의 마커를 여러 개 배치할 수 있으며 합계는 8대까지 |
| WaveDirector | Inspector의 Actor에서 Waves, Interval, Warning Ticks를 조정. 새 디렉터의 기본값은 10회, 160틱, 110틱이며 각 레벨에서 Waves를 별도로 지정한다. Waves와 Warning Ticks를 0으로 설정하면 보스부터 시작 |
| WaveDirector/Timeline | 스크립트 아이콘을 눌러 `actors/director.dum`의 ready와 fixed를 편집. 새 노드 스크립트도 같은 콜백과 상태 전달 규칙을 사용 |
| Boss | 비행 중심 위치, Boss 종류, 첫 Pattern, HP. 화면 안에 머물도록 중심 좌표를 제한 |
| Exit | Studio의 레벨 연결 정보다. 실제 캠페인 순서는 `scripts/stage.dum`의 `shuffleRoute()`가 정한다. |

적기는 화면 위쪽 바깥에서 진입해 웨이브 마커의 높이까지 틱당 3픽셀씩 내려온다. 이 지점에서 기종별 기동과 사격 타이머가 시작된다. 웨이브 번호는 1, 2, 3 순으로 반복된다. 한 마커의 기체는 18틱 간격으로 등장한다. Scout와 Swift는 공통 항공기다. Local light와 Local heavy는 맵에 따라 다른 모델을 사용한다.

사막에서 WaveA와 WaveB는 지상 진지다. X는 배치 기준선이고 Z는 길이 10단위인 각 구간 안에서 전차가 놓일 위치를 결정한다. Count는 한 구간에 배치할 최대 대수다. AirCover와 WaveC는 공중 편대다. 숲의 Local heavy도 지면에 고정한다.

## 전투

- R로 두 주무기를 전환한다. 처음부터 둘 다 사용할 수 있다. **P**는 확산탄을 1, 3, 5, 7갈래로 늘린다. **E**는 가까운 표적에 집중하는 레이저의 폭과 피해를 높인다. **V**는 록온 전격 강화, **+**는 장갑 회복, **N**은 노바 충전이다.
- 기체 중앙에 반경 5픽셀인 피격 범위를 표시한다. 적탄의 반경까지 더해 판정한다. 무적 상태에서는 중심이 하늘색으로 바뀐다.
- 작은 조준탄과 큰 원형 탄막은 피하고, 붉은 미사일은 두 주무기로 요격할 수 있다. 대형 레이저는 발사 1.5초 전에 예고한다. 전격은 2초 동안 원으로 경고한 뒤 0.7초간 발동한다. 발동한 원에 닿으면 무적과 노바 상태에서도 즉사한다.

## 스테이지 콘셉트

F5와 `make run`은 새 게임마다 1~7번 맵을 중복 없이 섞는다. 재도전하면 현재 맵을 다시 시작한다. 마지막 8판은 항상 우주다. F6와 `make level-run STAGE=숫자`는 해당 번호와 난이도로 시작해 번호순으로 이어진다.

| 맵 번호 | 지역 | 주로 등장하는 적 |
| --- | --- | --- |
| 1 | [바다](previews/stage_001.png) | 쾌속정, 포격함과 전투기 |
| 2 | [도시](previews/stage_002.png) | 헬기와 중형 공격기 |
| 3 | [사막](previews/stage_003.png) | 전차와 쌍열 자주포 |
| 4 | [폐허 도시](previews/stage_004.png) | 경·중형 보행 병기 |
| 5 | [숲](previews/stage_005.png) | 위장 헬기와 전차 |
| 6 | [용암지대](previews/stage_006.png) | 주황색 내열 보행 병기 |
| 7 | [높은 하늘](previews/stage_007.png) | 요격기와 대형 폭격기 |
| 8 | [우주](previews/stage_008.png) | 원반형 위성과 포격 위성 |

난이도는 이번 게임에서 몇 번째로 만난 스테이지인지에 따라 정한다. 첫 판은 한 마커에 최대 4기와 단순한 조준탄으로 시작한다. 2판부터 큰 탄막, 3판부터 미사일, 4판부터 대형 레이저, 5판부터 전격이 추가된다. 이후 편대 수와 체력이 늘고 공격이 겹친다. 모든 맵은 기본 14웨이브로 보스까지 117.5초다.

보스 등장 시간은 비행 시작부터 초당 20틱으로 계산하며 경고 5.5초를 포함한다. 카메라는 30도 기울어진 채 웨이브 진행 중에 +Y 방향으로 160틱당 2.5단위씩 전진한다. 사막은 160틱당 10단위씩 이동한다. 경고가 시작되거나 35단위(사막은 140단위)에 도달하면 전진을 멈춘다. 편집기에서 웨이브 수나 간격을 바꿀 때 이 이동 거리를 참고해 구조물을 배치한다. `scripts/display.dum`의 `worldOp(21,...)` 마지막 인수 60은 0.5도 단위이며 시점 위치도 함께 보정한다. 편집기에서는 `tools/layout_preview.gd`가 같은 각도에서 배경을 기체 배치 평면 아래로 투영한다. 건물의 실제 높이와 회전은 개별 배경 씬에서 편집한다.

## 배경과 게임 코드

- `scenery/sector_1.tscn`부터 `sector_8.tscn`까지 개별 배경을 정면 시점에서 편집한다. X와 Y로 배치하고 Z로 카메라와의 거리를 조정한다. 직접 자식인 MeshInstance3D를 사용한다. `scenery.tscn`은 여덟 배경을 X축 128단위, Y축 192단위 간격으로 배치하며 카메라는 Z=20에서 -Z를 바라본다.
- 재질은 불투명 StandardMaterial3D와 256×256 알베도 텍스처를 사용한다. `tools/bake_scenery.gd`는 생성 원본이며 다시 실행하면 개별 배경 씬을 덮어쓴다. 일반 빌드에서는 실행하지 않는다.
- `blaze.dum`은 게임 진행과 전투, `scripts/stage.dum`은 마커와 웨이브, `scripts/display.dum`은 카메라와 화면, `scripts/effects.dum`은 알파 합성과 발광을 담당한다. 게임 진입점은 `project.json`의 entry이고 `scripts/*.dum`은 함께 컴파일된다. 노드에 부착하는 클래스는 별도 `actors/`에 둔다.
- `tools/studio_play.gd`는 편집기에서 PC 플레이어를 실행한다. 카누는 컴파일된 VM, 액터, 레벨, 메시, 텍스처 데이터를 읽는다.
- 적 기체는 GAssetVault의 Synty Studios POLYGON Sci-Fi Space 팩에서 변환했다. 플레이어는 원본의 절차적 기체를 사용한다. 배경 정거장은 같은 팩의 SM_Ship_Station_05와 SM_Ship_Station_06에서 변환했다.
- [보스 8종 미리보기](previews/bosses.png)는 바다부터 우주까지 맵 번호 순서로 배치했다. 보스 모델 37~44는 각각 SM_Ship_Cruiser_03, Bomber_01, Fighter_Heavy_02, Stealth_04, Bomber_03, Cruiser_01, Stealth_05, Bomber_02를 사용한다. 각 파일의 공통 접두어는 `SM_Ship_`이다.
- 보스를 다시 생성하려면 Pillow 환경에서 `python3 tools/build_bosses.py <GLB 폴더> <libmeshoptimizer.so.0.20 경로>`를 실행한다. 일반 빌드는 변환된 `assets/fleet.bin`만 사용한다.

- `tools/build_fleet.py`는 기존 8개 모델 뒤에 맵별 전용 모델 16개와 차체·포탑 5개, 플레이어 롤 모델 8개를 생성한다. 모델 29~32는 왼쪽, 33~36은 오른쪽으로 각각 8도씩 최대 32도까지 기울어진다.
- 사구는 지형 생성 도구에 `-- --desert`를 전달해 단독으로 다시 만들 수 있다. 지형의 높이 함수를 변경할 때는 `scripts/ground.dum`의 `sandHeight()`에도 같은 식을 적용한다. `scripts/combat.dum`에서 미사일, 레이저, 전격과 예고 시간을 조절한다.

## 카누로 내보내기

`make link-package`로 SD용 `dist/blaze-storm-dumlet.zip`과 Dumlet Link용 `dist/link.zip`을 생성한다. `make deploy`는 전송 후 실행하고 `make deploy-only`는 설치만 한다. 앱 ID는 원본 게임과 같은 `blaze-storm`이다.

SD 배포판은 ZIP 안의 `GAME` 폴더를 SD 카드 최상위에 복사한다. 카누 메뉴 등록 파일과 아이콘, 배너, 실행 스크립트는 `caanoo/`에 있다. 배포용 빌드는 Studio SDK의 OpenGL ES 라이브러리를 포함하므로 SDK가 설치된 Studio 경로를 지정한다. 이 작업 환경에서 배경 필터를 적용한 빌드는 `make link-package STUDIO="$HOME/works/dumlet-studio" BLAZE_PLAYER=build/filter/linear.gpe`로 생성한다. 별도 플레이어를 지정하지 않으면 Studio 기본 플레이어를 사용한다.
