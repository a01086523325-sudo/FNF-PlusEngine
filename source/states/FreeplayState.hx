package states;

import flixel.FlxObject;
import flixel.addons.transition.FlxTransitionableState;
import flixel.effects.FlxFlicker;
import lime.app.Application;
import states.editors.MasterEditorMenu;
import options.OptionsState;
import backend.Song;
import states.PlayState;

enum MainMenuColumn {
	LEFT;
	CENTER;
	RIGHT;
}

class MainMenuState extends MusicBeatState
{
	public static var psychEngineVersion:String = '1.0.4'; // This is also used for Discord RPC
	public static var plusEngineVersion:String = '1.3.0';
	public static var curSelected:Int = 0;
	public static var curColumn:MainMenuColumn = CENTER;
	var allowMouse:Bool = true; //Turn this off to block mouse movement in menus

	var menuItems:FlxTypedGroup<FlxSprite>;
	var leftItem:FlxSprite;
	var rightItem:FlxSprite;

	//Centered/Text options
	var optionShit:Array<String> = [
		'story_mode',
		'freeplay',
		#if MODS_ALLOWED 'mods', #end
		'credits'
	];

	var leftOption:String = #if ACHIEVEMENTS_ALLOWED 'achievements' #else null #end;
	var rightOption:String = 'options';

	var magenta:FlxSprite;
	var camFollow:FlxObject;

	// 상단 검은 창 & 커스텀 숫자패드 UI
	var bdayBox:FlxSprite;
	var bdayPrompt:FlxText;
	var bdayInput:FlxText;
	var secretTyped:String = '';
	var secretOn:Bool = false;

	var numpadGroup:FlxTypedGroup<FlxSprite>;
	var numpadBtns:Array<FlxSprite> = [];
	var numpadLabels:Array<String> = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '지움', '0', '닫기'];
	var isNumpadOpen:Bool = false;

	override function create()
	{
		#if MODS_ALLOWED
		Mods.pushGlobalMods();
		#end
		Mods.loadTopMod();

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("In the Menus", null);
		#end

		persistentUpdate = persistentDraw = true;

		var yScroll:Float = 0.25;
		var bg:FlxSprite = new FlxSprite(-80).loadGraphic(Paths.image('menuBG'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.scrollFactor.set(0, yScroll);
		bg.setGraphicSize(Std.int(bg.width * 1.175));
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		camFollow = new FlxObject(0, 0, 1, 1);
		add(camFollow);

		magenta = new FlxSprite(-80).loadGraphic(Paths.image('menuDesat'));
		magenta.antialiasing = ClientPrefs.data.antialiasing;
		magenta.scrollFactor.set(0, yScroll);
		magenta.setGraphicSize(Std.int(magenta.width * 1.175));
		magenta.updateHitbox();
		magenta.screenCenter();
		magenta.visible = false;
		magenta.color = 0xFFfd719b;
		add(magenta);

		menuItems = new FlxTypedGroup<FlxSprite>();
		add(menuItems);

		for (num => option in optionShit)
		{
			var item:FlxSprite = createMenuItem(option, 0, (num * 140) + 90);
			item.y += (4 - optionShit.length) * 70; // Offsets for when you have anything other than 4 items
			item.screenCenter(X);
		}

		if (leftOption != null)
			leftItem = createMenuItem(leftOption, 60, 490);
		if (rightOption != null)
		{
			rightItem = createMenuItem(rightOption, FlxG.width - 60, 490);
			rightItem.x -= rightItem.width;
		}

		var plusVer:FlxText = new FlxText(12, FlxG.height - 64, 0, "Plus Engine v" + plusEngineVersion, 12);
		plusVer.scrollFactor.set();
		plusVer.setFormat("VCR OSD Mono", 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(plusVer);
		var psychVer:FlxText = new FlxText(12, FlxG.height - 44, 0, "Psych Engine v" + psychEngineVersion, 12);
		psychVer.scrollFactor.set();
		psychVer.setFormat("VCR OSD Mono", 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(psychVer);
		var fnfVer:FlxText = new FlxText(12, FlxG.height - 24, 0, "Friday Night Funkin' v" + Application.current.meta.get('version'), 12);
		fnfVer.scrollFactor.set();
		fnfVer.setFormat("VCR OSD Mono", 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(fnfVer);

		// 상단 검은 창 UI
		bdayBox = new FlxSprite(0, 12).makeGraphic(FlxG.width, 108, 0xFF000000);
		bdayBox.scrollFactor.set();
		bdayBox.alpha = 0;
		add(bdayBox);

		bdayPrompt = new FlxText(0, 22, FlxG.width, '비밀코드를 입력하십시오...', 24);
		bdayPrompt.setFormat(Paths.font('NotoSansKR-Medium.otf'), 24, 0xFFFF7018, CENTER);
		bdayPrompt.scrollFactor.set();
		bdayPrompt.alpha = 0;
		add(bdayPrompt);

		bdayInput = new FlxText(0, 64, FlxG.width, '', 32);
		bdayInput.setFormat(Paths.font('vcr.ttf'), 32, 0xFFFFDD88, CENTER);
		bdayInput.scrollFactor.set();
		bdayInput.alpha = 0;
		add(bdayInput);

		// 커스텀 3x4 숫자패드 생성
		buildNumpad();

		changeItem();

		#if ACHIEVEMENTS_ALLOWED
		var leDate = Date.now();
		if (leDate.getDay() == 5 && leDate.getHours() >= 18)
			Achievements.unlock('friday_night_play');

		#if MODS_ALLOWED
		Achievements.reloadList();
		#end
		#end

		#if TOUCH_CONTROLS_ALLOWED
		addTouchPad('LEFT_FULL', 'A_B_E');
		#end

		super.create();

		FlxG.camera.follow(camFollow, null, 0.06);
	}

	function buildNumpad():Void
	{
		numpadGroup = new FlxTypedGroup<FlxSprite>();
		numpadBtns = [];

		var panelW:Float = 340;
		var panelH:Float = 270;
		var px:Float = (FlxG.width - panelW) / 2;
		var py:Float = 140;

		var bg:FlxSprite = new FlxSprite(px, py).makeGraphic(Std.int(panelW), Std.int(panelH), 0xEE0C0E14);
		bg.scrollFactor.set();
		numpadGroup.add(bg);

		var topBar:FlxSprite = new FlxSprite(px, py).makeGraphic(Std.int(panelW), 4, 0xFFFF7018);
		topBar.scrollFactor.set();
		numpadGroup.add(topBar);

		var btnW:Float = 96;
		var btnH:Float = 52;
		var gapX:Float = 10;
		var gapY:Float = 8;
		var gridX:Float = px + 16;
		var gridY:Float = py + 18;

		for (i in 0...numpadLabels.length)
		{
			var col:Int = i % 3;
			var row:Int = Math.floor(i / 3);
			var bx:Float = gridX + col * (btnW + gapX);
			var by:Float = gridY + row * (btnH + gapY);

			var label:String = numpadLabels[i];
			var btnColor:Int = 0xFF242736;
			if (label == '지움') btnColor = 0xFF4A3322;
			else if (label == '닫기') btnColor = 0xFF5A2222;

			var btnBg:FlxSprite = new FlxSprite(bx, by).makeGraphic(Std.int(btnW), Std.int(btnH), btnColor);
			btnBg.scrollFactor.set();
			numpadGroup.add(btnBg);
			numpadBtns.push(btnBg);

			var btnTxt:FlxText = new FlxText(bx, by + 12, btnW, label, 22);
			btnTxt.setFormat(Paths.font('NotoSansKR-Medium.otf'), 22, FlxColor.WHITE, CENTER);
			btnTxt.scrollFactor.set();
			numpadGroup.add(btnTxt);
		}

		numpadGroup.visible = false;
		add(numpadGroup);
	}

	function openNumpad():Void
	{
		isNumpadOpen = true;
		secretTyped = '';
		if (bdayInput != null) bdayInput.text = '';
		fadeSecretUI(1, 0.12);
		numpadGroup.visible = true;
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
	}

	function closeNumpad():Void
	{
		isNumpadOpen = false;
		secretTyped = '';
		if (bdayInput != null) bdayInput.text = '';
		fadeSecretUI(0, 0.15);
		numpadGroup.visible = false;
		FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
	}

	function handleNumpadTap(label:String):Void
	{
		if (label == '닫기')
		{
			closeNumpad();
			return;
		}
		if (label == '지움')
		{
			if (secretTyped.length > 0)
			{
				secretTyped = secretTyped.substr(0, secretTyped.length - 1);
				if (bdayInput != null) bdayInput.text = secretTyped;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			}
			return;
		}
		handleSecretDigit(label);
	}

	function createMenuItem(name:String, x:Float, y:Float):FlxSprite
	{
		var menuItem:FlxSprite = new FlxSprite(x, y);
		menuItem.frames = Paths.getSparrowAtlas('mainmenu/menu_' + name);
		menuItem.animation.addByPrefix('idle', name + " idle", 24, true);
		menuItem.animation.addByPrefix('selected', name + " selected", 24, true);
		menuItem.animation.play('idle');
		menuItem.updateHitbox();

		menuItem.antialiasing = ClientPrefs.data.antialiasing;
		menuItem.scrollFactor.set();
		menuItems.add(menuItem);
		return menuItem;
	}

	var selectedSomethin:Bool = false;
	var timeNotMoving:Float = 0;

	override function update(elapsed:Float)
	{
		if (FlxG.sound.music.volume < 0.8)
			FlxG.sound.music.volume = Math.min(FlxG.sound.music.volume + 0.5 * elapsed, 0.8);

		if (!selectedSomethin && !secretOn)
		{
			// 키보드 숫자 입력 지원
			var k:Int = FlxG.keys.firstJustPressed();
			if (k >= 48 && k <= 57)
				handleSecretDigit(Std.string(k - 48));
			else if (k >= 96 && k <= 105)
				handleSecretDigit(Std.string(k - 96));
			else if (k == 8 && secretTyped.length > 0)
			{
				secretTyped = secretTyped.substr(0, secretTyped.length - 1);
				if (bdayInput != null) bdayInput.text = secretTyped;
				if (secretTyped.length == 0 && !isNumpadOpen) fadeSecretUI(0, 0.2);
			}

			// 터치 / 마우스 클릭 처리 (숫자패드 열기 및 버튼 터치)
			var justTapped:Bool = FlxG.mouse.justPressed;
			var tapX:Float = FlxG.mouse.x;
			var tapY:Float = FlxG.mouse.y;

			#if mobile
			for (t in FlxG.touches.list)
			{
				if (t.justPressed)
				{
					justTapped = true;
					tapX = t.x;
					tapY = t.y;
					break;
				}
			}
			#end

			if (justTapped)
			{
				if (!isNumpadOpen)
				{
					if (tapY < 140)
					{
						openNumpad();
						super.update(elapsed);
						return;
					}
				}
				else
				{
					for (i in 0...numpadBtns.length)
					{
						var b:FlxSprite = numpadBtns[i];
						if (tapX >= b.x && tapX <= b.x + b.width && tapY >= b.y && tapY <= b.y + b.height)
						{
							handleNumpadTap(numpadLabels[i]);
							break;
						}
					}
					super.update(elapsed);
					return;
				}
			}

			if (isNumpadOpen)
			{
				if (controls.BACK) closeNumpad();
				super.update(elapsed);
				return;
			}

			if (controls.UI_UP_P)
				changeItem(-1);

			if (controls.UI_DOWN_P)
				changeItem(1);

			var allowMouse:Bool = allowMouse;
			if (allowMouse && ((FlxG.mouse.deltaScreenX != 0 && FlxG.mouse.deltaScreenY != 0) || FlxG.mouse.justPressed))
			{
				allowMouse = false;
				FlxG.mouse.visible = true;
				timeNotMoving = 0;

				var selectedItem:FlxSprite;
				switch(curColumn)
				{
					case CENTER:
						selectedItem = menuItems.members[curSelected];
					case LEFT:
						selectedItem = leftItem;
					case RIGHT:
						selectedItem = rightItem;
				}

				if (leftOption != null && FlxG.mouse.overlaps(leftItem))
				{
					allowMouse = true;
					if (selectedItem != leftItem)
					{
						curColumn = LEFT;
						changeItem();
					}
				}
				else if (rightOption != null && FlxG.mouse.overlaps(rightItem))
				{
					allowMouse = true;
					if (selectedItem != rightItem)
					{
						curColumn = RIGHT;
						changeItem();
					}
				}
				else
				{
					var dist:Float = -1;
					var distItem:Int = -1;
					for (i in 0...optionShit.length)
					{
						var memb:FlxSprite = menuItems.members[i];
						if (FlxG.mouse.overlaps(memb))
						{
							var distance:Float = Math.sqrt(Math.pow(memb.getGraphicMidpoint().x - FlxG.mouse.screenX, 2) + Math.pow(memb.getGraphicMidpoint().y - FlxG.mouse.screenY, 2));
							if (dist < 0 || distance < dist)
							{
								dist = distance;
								distItem = i;
								allowMouse = true;
							}
						}
					}

					if (distItem != -1 && selectedItem != menuItems.members[distItem])
					{
						curColumn = CENTER;
						curSelected = distItem;
						changeItem();
					}
				}
			}
			else
			{
				timeNotMoving += elapsed;
				if (timeNotMoving > 2) FlxG.mouse.visible = false;
			}

			switch(curColumn)
			{
				case CENTER:
					if (controls.UI_LEFT_P && leftOption != null)
					{
						curColumn = LEFT;
						changeItem();
					}
					else if (controls.UI_RIGHT_P && rightOption != null)
					{
						curColumn = RIGHT;
						changeItem();
					}

				case LEFT:
					if (controls.UI_RIGHT_P)
					{
						curColumn = CENTER;
						changeItem();
					}

				case RIGHT:
					if (controls.UI_LEFT_P)
					{
						curColumn = CENTER;
						changeItem();
					}
			}

			if (controls.BACK)
			{
				selectedSomethin = true;
				FlxG.mouse.visible = false;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(new TitleState());
			}

			if (controls.ACCEPT || (FlxG.mouse.justPressed && allowMouse && FlxG.mouse.y >= 140))
			{
				FlxG.sound.play(Paths.sound('confirmMenu'));
				selectedSomethin = true;
				FlxG.mouse.visible = false;
				fadeSecretUI(0, 0.1);

				if (ClientPrefs.data.flashing)
					FlxFlicker.flicker(magenta, 1.1, 0.15, false);

				var item:FlxSprite;
				var option:String;
				switch(curColumn)
				{
					case CENTER:
						option = optionShit[curSelected];
						item = menuItems.members[curSelected];

					case LEFT:
						option = leftOption;
						item = leftItem;

					case RIGHT:
						option = rightOption;
						item = rightItem;
				}

				FlxFlicker.flicker(item, 1, 0.06, false, false, function(flick:FlxFlicker)
				{
					switch (option)
					{
						case 'story_mode':
							MusicBeatState.switchState(new StoryMenuState());
						case 'freeplay':
							MusicBeatState.switchState(new FreeplayState());

						#if MODS_ALLOWED
						case 'mods':
							MusicBeatState.switchState(new ModsMenuState());
						#end

						#if ACHIEVEMENTS_ALLOWED
						case 'achievements':
							MusicBeatState.switchState(new AchievementsMenuState());
						#end

						case 'credits':
							MusicBeatState.switchState(new CreditsState());
						case 'options':
							MusicBeatState.switchState(new OptionsState());
							OptionsState.onPlayState = false;
							if (PlayState.SONG != null)
							{
								PlayState.SONG.arrowSkin = null;
								PlayState.SONG.splashSkin = null;
								PlayState.stageUI = 'normal';
							}
					}
				});

				for (memb in menuItems)
				{
					if (memb == item)
						continue;

					FlxTween.tween(memb, {alpha: 0}, 0.4, {ease: FlxEase.quadOut});
				}
			}
			#if desktop
			if (controls.justPressed('debug_1') #if TOUCH_CONTROLS_ALLOWED || touchPad.buttonE.justPressed #end)
			{
				selectedSomethin = true;
				FlxG.mouse.visible = false;
				MusicBeatState.switchState(new MasterEditorMenu());
			}
			#end
		}

		super.update(elapsed);
	}

	function fadeSecretUI(targetAlpha:Float, duration:Float):Void
	{
		if (bdayBox != null)
		{
			FlxTween.cancelTweensOf(bdayBox);
			if (duration <= 0) bdayBox.alpha = targetAlpha * 0.85;
			else FlxTween.tween(bdayBox, {alpha: targetAlpha * 0.85}, duration);
		}
		if (bdayPrompt != null)
		{
			FlxTween.cancelTweensOf(bdayPrompt);
			if (duration <= 0) bdayPrompt.alpha = targetAlpha;
			else FlxTween.tween(bdayPrompt, {alpha: targetAlpha}, duration);
		}
		if (bdayInput != null)
		{
			FlxTween.cancelTweensOf(bdayInput);
			if (duration <= 0) bdayInput.alpha = targetAlpha;
			else FlxTween.tween(bdayInput, {alpha: targetAlpha}, duration);
		}
	}

	function resetSecretInput():Void
	{
		secretTyped = '';
		if (bdayInput != null) bdayInput.text = '';
		FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
		if (!isNumpadOpen) fadeSecretUI(0, 0.25);
	}

	function handleSecretDigit(digit:String):Void
	{
		if (selectedSomethin || secretOn) return;
		secretTyped += digit;
		if (secretTyped.length > 4) secretTyped = secretTyped.substr(secretTyped.length - 4);

		if (bdayBox != null)
		{
			FlxTween.cancelTweensOf(bdayBox);
			bdayBox.alpha = 0.85;
		}
		if (bdayPrompt != null)
		{
			FlxTween.cancelTweensOf(bdayPrompt);
			bdayPrompt.alpha = 1;
		}
		if (bdayInput != null)
		{
			FlxTween.cancelTweensOf(bdayInput);
			bdayInput.text = secretTyped;
			bdayInput.alpha = 1;
		}

		FlxG.sound.play(Paths.sound('scrollMenu'), 0.45);
		if (secretTyped == '0717') start0717Battle();
		else if (secretTyped == '0913') startKaoruBirthday();
		else if (secretTyped.length >= 4) resetSecretInput();
	}

	function start0717Battle():Void
	{
		secretOn = true;
		secretTyped = '';
		isNumpadOpen = false;
		if (numpadGroup != null) numpadGroup.visible = false;
		selectedSomethin = true;
		allowMouse = false;
		if (FlxG.sound.music != null) FlxG.sound.music.stop();
		Mods.currentModDirectory = 'eva';
		FlxG.save.data.oc0717Unlocked = true;
		FlxG.save.flush();

		var songLowercase:String = Paths.formatToSongPath('otaku-signal');
		PlayState.SONG = Song.loadFromJson(songLowercase, songLowercase);
		PlayState.isStoryMode = false;
		PlayState.storyDifficulty = 0;
		fadeSecretUI(0, 0.1);
		FlxG.mouse.visible = false;
		LoadingState.prepareToSong();
		LoadingState.loadAndSwitchState(new PlayState());
	}

	function startKaoruBirthday():Void
	{
		secretOn = true;
		secretTyped = '';
		isNumpadOpen = false;
		if (numpadGroup != null) numpadGroup.visible = false;
		selectedSomethin = true;
		allowMouse = false;
		if (FlxG.sound.music != null) FlxG.sound.music.stop();
		Mods.currentModDirectory = 'eva';

		var songLowercase:String = Paths.formatToSongPath('Birthday Party');
		PlayState.SONG = Song.loadFromJson(songLowercase, songLowercase);
		PlayState.isStoryMode = false;
		PlayState.storyDifficulty = 0;
		fadeSecretUI(0, 0.1);
		FlxG.mouse.visible = false;
		LoadingState.prepareToSong();
		LoadingState.loadAndSwitchState(new PlayState());
	}

	function changeItem(change:Int = 0)
	{
		if (change != 0) curColumn = CENTER;
		curSelected = FlxMath.wrap(curSelected + change, 0, optionShit.length - 1);
		FlxG.sound.play(Paths.sound('scrollMenu'));

		for (item in menuItems)
		{
			item.animation.play('idle');
			item.centerOffsets();
		}

		var selectedItem:FlxSprite;
		switch(curColumn)
		{
			case CENTER:
				selectedItem = menuItems.members[curSelected];
			case LEFT:
				selectedItem = leftItem;
			case RIGHT:
				selectedItem = rightItem;
		}
		selectedItem.animation.play('selected');
		selectedItem.centerOffsets();
		camFollow.y = selectedItem.getGraphicMidpoint().y;
	}
}
