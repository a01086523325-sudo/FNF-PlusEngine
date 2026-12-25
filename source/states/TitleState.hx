package states;

import backend.AssetLoader;
import backend.ClientPrefs;
import flixel.input.keyboard.FlxKey;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup;
import flixel.input.gamepad.FlxGamepad;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import objects.VideoSprite;
import openfl.utils.AssetType;
import shaders.ColorSwap;
import states.StoryMenuState;
import states.MainMenuStateSelector;
#if mobile
import mobile.backend.TouchUtil;
#end

typedef TitleData =
{
	public var titlex:Float;
	public var titley:Float;
	public var startx:Float;
	public var starty:Float;
	public var gfx:Float;
	public var gfy:Float;
	public var backgroundSprite:String;
	public var bpm:Float;

	@:optional public var animation:String;
	@:optional public var dance_left:Array<Int>;
	@:optional public var dance_right:Array<Int>;
	@:optional public var idle:Bool;
}

class TitleState extends MusicBeatState
{
	public static var muteKeys:Array<FlxKey> = [FlxKey.ZERO];
	public static var volumeDownKeys:Array<FlxKey> = [FlxKey.NUMPADMINUS, FlxKey.MINUS];
	public static var volumeUpKeys:Array<FlxKey> = [FlxKey.NUMPADPLUS, FlxKey.PLUS];

	public static var initialized:Bool = false;
	public static var introVideoPlayed:Bool = false;
	static var loadedModContext:String = null;

	public var forceShowIntro:Bool = false;

	public var credGroup:FlxGroup = new FlxGroup();
	public var textGroup:FlxGroup = new FlxGroup();
	public var blackScreen:FlxSprite;
	public var credTextShit:Alphabet;
	public var ngSpr:FlxSprite;

	public var titleTextColors:Array<FlxColor> = [0xFFFF7018, 0xFFD61C24]; // 에반게리온 풍: 주황 ↔ 붉은색
	public var titleTextAlphas:Array<Float> = [1, .64];

	public var curWacky:Array<String> = [];

	public var wackyImage:FlxSprite;

	#if TITLE_SCREEN_EASTER_EGG
	public final easterEggKeys:Array<String> = ['SHADOW', 'RIVEREN', 'BBPANZU', 'PESSY'];
	public final allowedKeys:String = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
	public var easterEggKeysBuffer:String = '';
	#end

	public var showingIntro:Bool = false;
	public var introFinished:Bool = false;
	public var skipTimer:Float = 0;
	public var canSkip:Bool = true;
	var introVideo:VideoSprite;
	var waitingForIntroVideo:Bool = false;

	function isKorean():Bool
	{
		return ClientPrefs.data.language != null && ClientPrefs.data.language.toLowerCase().indexOf('ko') != -1;
	}

	override public function create():Void
	{
		#if MODS_ALLOWED
		Mods.loadTopMod();
		var modContext:String = Mods.currentModDirectory + '|' + Mods.getGlobalMods().join('|');
		if (loadedModContext != modContext)
		{
			loadedModContext = modContext;
			initialized = false;
			introVideoPlayed = false;
			if (FlxG.sound.music != null)
				FlxG.sound.music.stop();
		}
		#end

		Paths.clearStoredMemory();
		super.create();
		Paths.clearUnusedMemory();

		if (!initialized)
		{
			ClientPrefs.loadPrefs();
			Language.reloadPhrases();
			shaders.ColorblindFilter.UpdateColors();
		}

		if (FlxG.save.data.introFinished == null)
			FlxG.save.data.introFinished = false;

		#if CHECK_FOR_UPDATES
		if (ClientPrefs.data.checkForUpdates)
		{
			try
			{
				var updateVersion = CoolUtil.checkForUpdates();
			}
			catch (e:Dynamic)
			{
				trace('Error checking for updates: ' + e);
			}
		}
		#end

		curWacky = FlxG.random.getObject(getIntroTextShit());

		if (!initialized || forceShowIntro)
		{
			if (FlxG.save.data != null && Reflect.hasField(FlxG.save.data, 'fullscreen'))
				backend.WindowMode.applyFullscreenPreference(Reflect.field(FlxG.save.data, 'fullscreen') == true);
			else
				backend.WindowMode.markFullscreenPreferenceReady();
			persistentUpdate = true;
			persistentDraw = true;
			if (!initialized)
				MobileData.init();
		}

		if (FlxG.save.data.weekCompleted != null)
		{
			StoryMenuState.weekCompleted = FlxG.save.data.weekCompleted;
		}

		FlxG.mouse.visible = false;

		#if FREEPLAY
		MusicBeatState.switchState(FreeplayStateSelector.create());
		#elseif CHARTING
		MusicBeatState.switchState(backend.ScriptableState.tryCreate('ChartingState', new ChartingState()));
		#else
		if (FlxG.save.data.flashing == null && !FlashingState.leftState)
		{
			controls.isInSubstate = false;
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
			MusicBeatState.switchState(backend.ScriptableState.tryCreate('FlashingState', new FlashingState()));
		}
		else
		{
			startIntroAfterVideoGate();
		}
		#end
	}

	function startIntroAfterVideoGate():Void
	{
		#if VIDEOS_ALLOWED
		if (shouldPlayIntroVideo())
		{
			playIntroVideo();
			return;
		}
		#end

		startIntro();
	}

	#if VIDEOS_ALLOWED
	function shouldPlayIntroVideo():Bool
	{
		return ClientPrefs.data.titleIntroVideo && !introVideoPlayed && AssetLoader.exists(Paths.video('intro'), AssetType.BINARY);
	}

	function playIntroVideo():Void
	{
		introVideoPlayed = true;
		waitingForIntroVideo = true;
		persistentUpdate = true;
		FlxG.camera.bgColor = FlxColor.BLACK;

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		introVideo = new VideoSprite(Paths.video('intro'), false, true, false);
		introVideo.finishCallback = finishIntroVideo;
		introVideo.onSkip = finishIntroVideo;
		add(introVideo);
		introVideo.play();
	}

	function finishIntroVideo():Void
	{
		if (!waitingForIntroVideo)
			return;

		waitingForIntroVideo = false;
		var video:VideoSprite = introVideo;
		introVideo = null;
		if (video != null)
		{
			remove(video, false);
		}
		startIntro();
	}
	#end

	var logoBl:FlxSprite;
	var gfDance:FlxSprite;
	var danceLeft:Bool = false;
	var titleText:FlxSprite;
	var swagShader:ColorSwap = null;

	function startIntro()
	{
		persistentUpdate = true;

		if (!initialized && FlxG.sound.music == null)
		{
			FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
			FlxG.sound.music.fadeIn(4, 0, 0.7);
		}
		else if (!initialized && FlxG.sound.music != null)
		{
			FlxG.sound.music.stop();
			FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
			FlxG.sound.music.fadeIn(4, 0, 0.7);
		}

		loadJsonData();
		#if TITLE_SCREEN_EASTER_EGG easterEggData(); #end
		Conductor.bpm = musicBPM;

		logoBl = new FlxSprite(logoPosition.x, logoPosition.y);
		var logoName:String = isKorean() ? 'logoBumpin_kr' : 'logoBumpin';
		logoBl.frames = Paths.getSparrowAtlas(logoName);
		logoBl.antialiasing = ClientPrefs.data.antialiasing;

		logoBl.animation.addByPrefix('bump', 'logo bumpin', 24, false);
		logoBl.animation.play('bump');
		logoBl.updateHitbox();

		gfDance = new FlxSprite(gfPosition.x, gfPosition.y);
		gfDance.antialiasing = ClientPrefs.data.antialiasing;

		if (ClientPrefs.data.shaders)
		{
			swagShader = new ColorSwap();
			gfDance.shader = swagShader.shader;
			logoBl.shader = swagShader.shader;
		}

		gfDance.frames = Paths.getSparrowAtlas(characterImage);
		if (!useIdle)
		{
			gfDance.animation.addByIndices('danceLeft', animationName, danceLeftFrames, "", 24, false);
			gfDance.animation.addByIndices('danceRight', animationName, danceRightFrames, "", 24, false);
			gfDance.animation.play('danceRight');
		}
		else
		{
			gfDance.animation.addByPrefix('idle', animationName, 24, false);
			gfDance.animation.play('idle');
		}

		var animFrames:Array<FlxFrame> = [];
		titleText = new FlxSprite(enterPosition.x, enterPosition.y);
		titleText.frames = Paths.getSparrowAtlas('titleEnter');
		@:privateAccess
		{
			titleText.animation.findByPrefix(animFrames, "ENTER IDLE");
			titleText.animation.findByPrefix(animFrames, "ENTER FREEZE");
		}

		if (newTitle = animFrames.length > 0)
		{
			titleText.animation.addByPrefix('idle', "ENTER IDLE", 24);
			titleText.animation.addByPrefix('press', ClientPrefs.data.flashing ? "ENTER PRESSED" : "ENTER FREEZE", 24);
		}
		else
		{
			titleText.animation.addByPrefix('idle', "Press Enter to Begin", 24);
			titleText.animation.addByPrefix('press', "ENTER PRESSED", 24);
		}
		titleText.animation.play('idle');
		titleText.updateHitbox();

		blackScreen = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		blackScreen.scale.set(FlxG.width, FlxG.height);
		blackScreen.updateHitbox();
		credGroup.add(blackScreen);

		credTextShit = new Alphabet(0, 0, "", true);
		credTextShit.screenCenter();
		credTextShit.visible = false;

		var newgroundsLogo:FlxGraphic = Paths.image('newgrounds_logo');
		ngSpr = new FlxSprite(0, FlxG.height * 0.52);
		if (newgroundsLogo != null)
			ngSpr.loadGraphic(newgroundsLogo);
		else
		{
			trace('[WARN] Missing newgrounds_logo; continuing title intro without it.');
			ngSpr.makeGraphic(1, 1, FlxColor.TRANSPARENT);
		}
		ngSpr.visible = false;
		ngSpr.setGraphicSize(Std.int(ngSpr.width * 0.8));
		ngSpr.updateHitbox();
		ngSpr.screenCenter(X);
		ngSpr.antialiasing = ClientPrefs.data.antialiasing;

		add(gfDance);
		add(logoBl);
		add(titleText);
		add(credGroup);
		add(ngSpr);

		if (initialized && !forceShowIntro)
			skipIntro();
		else
		{
			initialized = true;
			forceShowIntro = false;
		}
	}

	var characterImage:String = 'gfDanceTitle';
	var animationName:String = 'gfDance';

	var gfPosition:FlxPoint = FlxPoint.get(512, 40);
	var logoPosition:FlxPoint = FlxPoint.get(-150, -100);
	var enterPosition:FlxPoint = FlxPoint.get(100, 576);

	var useIdle:Bool = false;
	var musicBPM:Float = 102;
	var danceLeftFrames:Array<Int> = [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29];
	var danceRightFrames:Array<Int> = [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];

	function loadJsonData()
	{
		if (Paths.fileExists('images/gfDanceTitle.json', TEXT))
		{
			var titleRaw:String = Paths.getTextFromFile('images/gfDanceTitle.json');
			if (titleRaw != null)
				titleRaw = StringTools.trim(titleRaw);
			if (titleRaw != null && titleRaw.length > 0)
			{
				try
				{
					var titleJSON:TitleData = jsonmod.Json.parse(titleRaw);
					gfPosition.set(titleJSON.gfx, titleJSON.gfy);
					logoPosition.set(titleJSON.titlex, titleJSON.titley);
					enterPosition.set(titleJSON.startx, titleJSON.starty);
					musicBPM = titleJSON.bpm;

					if (titleJSON.animation != null && titleJSON.animation.length > 0)
						animationName = titleJSON.animation;
					if (titleJSON.dance_left != null && titleJSON.dance_left.length > 0)
						danceLeftFrames = titleJSON.dance_left;
					if (titleJSON.dance_right != null && titleJSON.dance_right.length > 0)
						danceRightFrames = titleJSON.dance_right;
					useIdle = (titleJSON.idle == true);

					if (titleJSON.backgroundSprite != null && StringTools.trim(titleJSON.backgroundSprite).length > 0)
					{
						var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image(titleJSON.backgroundSprite));
						bg.antialiasing = ClientPrefs.data.antialiasing;
						add(bg);
					}
				}
				catch (e:Dynamic)
				{
					trace('[WARN] Title JSON might be broken, using default values: $e');
				}
			}
			else
				trace('[WARN] No Title JSON detected, using default values.');
		}
	}

	function easterEggData()
	{
		if (FlxG.save.data.psychDevsEasterEgg == null)
			FlxG.save.data.psychDevsEasterEgg = '';
		var easterEgg:String = FlxG.save.data.psychDevsEasterEgg;
		switch (easterEgg.toUpperCase())
		{
			case 'SHADOW':
				characterImage = 'ShadowBump';
				animationName = 'Shadow Title Bump';
				gfPosition.x += 210;
				gfPosition.y += 40;
				useIdle = true;
			case 'RIVEREN':
				characterImage = 'ZRiverBump';
				animationName = 'River Title Bump';
				gfPosition.x += 180;
				gfPosition.y += 40;
				useIdle = true;
			case 'BBPANZU':
				characterImage = 'BBBump';
				animationName = 'BB Title Bump';
				danceLeftFrames = [14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27];
				danceRightFrames = [27, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13];
				gfPosition.x += 45;
				gfPosition.y += 100;
			case 'PESSY':
				characterImage = 'PessyBump';
				animationName = 'Pessy Title Bump';
				gfPosition.x += 165;
				gfPosition.y += 60;
				danceLeftFrames = [29, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];
				danceRightFrames = [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28];
		}
	}

	function getIntroTextShit():Array<Array<String>>
	{
		var firstArray:Array<String> = [];
		#if MODS_ALLOWED
		var introFile:String = (isKorean() && Paths.fileExists('data/introText-ko-KR.txt', TEXT)) ? 'data/introText-ko-KR.txt' : 'data/introText.txt';
		firstArray = Mods.mergeAllTextsNamed(introFile);
		#end
		if (firstArray == null || firstArray.length == 0)
		{
			#if TRANSLATIONS_ALLOWED
			var localizedIntros:Array<Array<String>> = Language.getLocalizedIntroTexts();
			if (localizedIntros != null && localizedIntros.length > 0)
				return localizedIntros;
			#end

			var fullText:String = AssetLoader.loadText(Paths.txt('introText'));
			if (fullText != null && fullText.length > 0)
				firstArray = fullText.split('\n');
		}
		if (firstArray == null)
			firstArray = [];

		var swagGoodArray:Array<Array<String>> = [];

		for (i in firstArray)
		{
			if (i != null && StringTools.trim(i).length > 0)
				swagGoodArray.push(i.split('--'));
		}

		if (swagGoodArray.length == 0)
			swagGoodArray.push([
				Language.getPhrase('states.title.intro.fallback_first', 'Psych Engine'),
				Language.getPhrase('states.title.intro.fallback_second', 'Plus Engine')
			]);

		return swagGoodArray;
	}

	var transitioning:Bool = false;

	private static var playJingle:Bool = false;

	var newTitle:Bool = false;
	var titleTimer:Float = 0;

	override function update(elapsed:Float)
	{
		#if android
		if (FlxG.android.justReleased.BACK && !transitioning)
		{
			AndroidTools.finishActivity();
			return;
		}
		#end

		#if VIDEOS_ALLOWED
		if (waitingForIntroVideo)
		{
			if ((FlxG.keys.justPressed.ENTER #if mobile || TouchUtil.justPressed #end) && introVideo != null)
			{
				introVideo.skip();
				return;
			}
			super.update(elapsed);
			return;
		}
		#end

		if (showingIntro && canSkip)
		{
			var pressedSkip:Bool = false;

			#if mobile
			pressedSkip = TouchUtil.justPressed || controls.ACCEPT;
			#else
			pressedSkip = FlxG.keys.justPressed.ENTER || controls.ACCEPT;

			var gamepad:FlxGamepad = FlxG.gamepads.lastActive;
			if (gamepad != null && gamepad.justPressed.START)
			{
				pressedSkip = true;
			}
			#end
		}

		if (!showingIntro)
		{
			if (FlxG.sound.music != null)
				Conductor.songPosition = FlxG.sound.music.time;

			var pressedEnter:Bool = FlxG.keys.justPressed.ENTER || controls.ACCEPT;
			#if mobile
			pressedEnter = pressedEnter || TouchUtil.justPressed;
			#end

			var gamepad:FlxGamepad = FlxG.gamepads.lastActive;

			if (gamepad != null)
			{
				if (gamepad.justPressed.START)
					pressedEnter = true;

				#if switch
				if (gamepad.justPressed.B)
					pressedEnter = true;
				#end
			}

			if (newTitle)
			{
				titleTimer += FlxMath.bound(elapsed, 0, 1);
				if (titleTimer > 2)
					titleTimer -= 2;
			}

			if (initialized && !transitioning && skippedIntro)
			{
				if (newTitle && !pressedEnter)
				{
					var timer:Float = titleTimer;
					if (timer >= 1)
						timer = (-timer) + 2;

					timer = FlxEase.quadInOut(timer);

					titleText.color = FlxColor.interpolate(titleTextColors[0], titleTextColors[1], timer);
					titleText.alpha = FlxMath.lerp(titleTextAlphas[0], titleTextAlphas[1], timer);
				}

				if (pressedEnter)
				{
					titleText.color = FlxColor.WHITE;
					titleText.alpha = 1;

					if (titleText != null)
						titleText.animation.play('press');

					FlxG.camera.flash(ClientPrefs.data.flashing ? 0xFFD61C24 : 0x4CD61C24, 1);
					FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);

					transitioning = true;

					new FlxTimer().start(1, function(tmr:FlxTimer)
					{
						MusicBeatState.switchState(MainMenuStateSelector.create());
						closedState = true;
					});
				}
				#if TITLE_SCREEN_EASTER_EGG
				else if (FlxG.keys.firstJustPressed() != FlxKey.NONE)
				{
					var keyPressed:FlxKey = FlxG.keys.firstJustPressed();
					var keyName:String = Std.string(keyPressed);
					if (allowedKeys.contains(keyName))
					{
						easterEggKeysBuffer += keyName;
						if (easterEggKeysBuffer.length >= 32)
							easterEggKeysBuffer = easterEggKeysBuffer.substring(1);

						for (wordRaw in easterEggKeys)
						{
							var word:String = wordRaw.toUpperCase();
							if (StringTools.contains(easterEggKeysBuffer, word))
							{
								if (FlxG.save.data.psychDevsEasterEgg == word)
									FlxG.save.data.psychDevsEasterEgg = '';
								else
									FlxG.save.data.psychDevsEasterEgg = word;
								FlxG.save.flush();

								FlxG.sound.play(Paths.sound('secret'));

								var black:FlxSprite = new FlxSprite(0, 0).makeGraphic(1, 1, FlxColor.BLACK);
								black.scale.set(FlxG.width, FlxG.height);
								black.updateHitbox();
								black.alpha = 0;
								add(black);

								FlxTween.tween(black, {alpha: 1}, 1, {
									onComplete: function(twn:FlxTween)
									{
										FlxTransitionableState.skipNextTransIn = true;
										FlxTransitionableState.skipNextTransOut = true;
										MusicBeatState.switchState(backend.ScriptableState.tryCreateLazy('TitleState', function() return new TitleState()));
									}
								});
								FlxG.sound.music.fadeOut();
								if (FreeplayState.vocals != null)
								{
									FreeplayState.vocals.fadeOut();
								}
								closedState = true;
								transitioning = true;
								playJingle = true;
								easterEggKeysBuffer = '';
								break;
							}
						}
					}
				}
				#end
			}

			if (initialized && pressedEnter && !skippedIntro)
			{
				skipIntro();
			}

			if (swagShader != null)
			{
				if (controls.UI_LEFT)
					swagShader.hue -= elapsed * 0.1;
				if (controls.UI_RIGHT)
					swagShader.hue += elapsed * 0.1;
			}
		}

		super.update(elapsed);
	}

	function createCoolText(textArray:Array<String>, ?offset:Float = 0)
	{
		for (i in 0...textArray.length)
		{
			var money:FlxText = new FlxText(0, 0, FlxG.width, textArray[i], 52);
			money.setFormat(Paths.font("NotoSansKR-Medium.otf"), 52, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			money.borderSize = 4;
			money.screenCenter(X);
			money.y += (i * 68) + 200 + offset;
			if (credGroup != null && textGroup != null)
			{
				credGroup.add(money);
				textGroup.add(money);
			}
		}
	}

	function addMoreText(text:String, ?offset:Float = 0)
	{
		if (textGroup != null && credGroup != null)
		{
			var coolText:FlxText = new FlxText(0, 0, FlxG.width, text, 52);
			coolText.setFormat(Paths.font("NotoSansKR-Medium.otf"), 52, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			coolText.borderSize = 4;
			coolText.screenCenter(X);
			coolText.y += (textGroup.length * 68) + 200 + offset;
			credGroup.add(coolText);
			textGroup.add(coolText);
		}
	}

	function deleteCoolText()
	{
		while (textGroup.members.length > 0)
		{
			credGroup.remove(textGroup.members[0], true);
			textGroup.remove(textGroup.members[0], true);
		}
	}

	private var sickBeats:Int = 0;

	public static var closedState:Bool = false;

	override function beatHit()
	{
		super.beatHit();

		if (logoBl != null)
			logoBl.animation.play('bump', true);

		if (gfDance != null)
		{
			danceLeft = !danceLeft;
			if (!useIdle)
			{
				if (danceLeft)
					gfDance.animation.play('danceRight');
				else
					gfDance.animation.play('danceLeft');
			}
			else if (curBeat % 2 == 0)
				gfDance.animation.play('idle', true);
		}

		if (!closedState && !showingIntro)
		{
			sickBeats++;
			switch (sickBeats)
			{
				case 1:
					FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
					FlxG.sound.music.fadeIn(4, 0, 0.7);
				case 2:
					createCoolText([isKorean() ? '특무기관 NERV 본부' : 'SPECIAL AGENCY NERV HQ'], 40);
				case 4:
					addMoreText(isKorean() ? '슈퍼컴퓨터 MAGI 시스템 가동' : 'SUPERCOMPUTER MAGI ONLINE', 40);
				case 5:
					deleteCoolText();
				case 6:
					createCoolText([isKorean() ? '엔진 구동' : 'POWERED BY'], -40);
				case 8:
					addMoreText('Plus Engine', -40);
				case 9:
					deleteCoolText();
					ngSpr.visible = false;
				case 10:
					createCoolText([curWacky[0]]);
				case 12:
					addMoreText(curWacky[1]);
				case 13:
					deleteCoolText();
				case 14:
					addMoreText(isKorean() ? '에반게리온' : 'EVANGELION');
				case 15:
					addMoreText(isKorean() ? '프라이데이' : 'FRIDAY');
				case 16:
					addMoreText(isKorean() ? '임팩트' : 'IMPACT');

				case 17:
					skipIntro();
			}
		}
	}

	var skippedIntro:Bool = false;
	var increaseVolume:Bool = false;

	function skipIntro():Void
	{
		if (!skippedIntro)
		{
			#if TITLE_SCREEN_EASTER_EGG
			if (playJingle)
			{
				playJingle = false;
				var easteregg:String = FlxG.save.data.psychDevsEasterEgg;
				if (easteregg == null)
					easteregg = '';
				easteregg = easteregg.toUpperCase();

				var sound:FlxSound = null;
				switch (easteregg)
				{
					case 'RIVEREN':
						sound = FlxG.sound.play(Paths.sound('JingleRiver'));
					case 'SHADOW':
						FlxG.sound.play(Paths.sound('JingleShadow'));
					case 'BBPANZU':
						sound = FlxG.sound.play(Paths.sound('JingleBB'));
					case 'PESSY':
						sound = FlxG.sound.play(Paths.sound('JinglePessy'));

					default:
						remove(ngSpr);
						remove(credGroup);
						FlxG.camera.flash(FlxColor.WHITE, 2);
						skippedIntro = true;

						FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
						FlxG.sound.music.fadeIn(4, 0, 0.7);
						return;
				}

				transitioning = true;
				if (easteregg == 'SHADOW')
				{
					new FlxTimer().start(3.2, function(tmr:FlxTimer)
					{
						remove(ngSpr);
						remove(credGroup);
						FlxG.camera.flash(FlxColor.WHITE, 0.6);
						transitioning = false;
					});
				}
				else
				{
					remove(ngSpr);
					remove(credGroup);
					FlxG.camera.flash(FlxColor.WHITE, 3);
					sound.onComplete = function()
					{
						FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
						FlxG.sound.music.fadeIn(4, 0, 0.7);
						transitioning = false;
						#if ACHIEVEMENTS_ALLOWED
						if (easteregg == 'PESSY')
							Achievements.unlock('pessy_easter_egg');
						#end
					};
				}
			}
			else
			#end
			{
				remove(ngSpr);
				remove(credGroup);
				FlxG.camera.flash(0xFFD61C24, 4);

				var easteregg:String = FlxG.save.data.psychDevsEasterEgg;
				if (easteregg == null)
					easteregg = '';
				easteregg = easteregg.toUpperCase();
				#if TITLE_SCREEN_EASTER_EGG
				if (easteregg == 'SHADOW')
				{
					FlxG.sound.music.fadeOut();
					if (FreeplayState.vocals != null)
					{
						FreeplayState.vocals.fadeOut();
					}
				}
				#end
			}
			skippedIntro = true;
		}
	}

	override function destroy()
	{
		#if VIDEOS_ALLOWED
		if (introVideo != null)
		{
			var video:VideoSprite = introVideo;
			introVideo = null;
			waitingForIntroVideo = false;
			remove(video, true);
			video.destroy();
		}
		#end
		super.destroy();
	}
}
