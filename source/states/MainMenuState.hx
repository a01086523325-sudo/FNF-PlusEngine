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

	// 커스텀 숫자패드 & 오른쪽 위 트리거 버튼 UI
	var secretTyped:String = '';
	var secretOn:Bool = false;

	var secretTriggerBtn:FlxSprite;
	var secretTriggerTxt:FlxText;

	var numpadGroup:FlxTypedGroup<FlxSprite>;
	var numpadInputTxt:FlxText;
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

		// 오른쪽 위 구석 작은 비밀코드 트리거 버튼 [CODE]
		var trigW:Int = 96;
		var trigH:Int = 40;
		var trigX:Float = FlxG.width - trigW - 14;
		var trigY:Float = 14;

		secretTriggerBtn = new FlxSprite(trigX, trigY).makeGraphic(trigW, trigH, 0x990C0E14);
		secretTriggerBtn.scrollFactor.set();
		secretTriggerBtn.updateHitbox();
		add(secretTriggerBtn);

		secretTriggerTxt = new FlxText(trigX, trigY + 9, trigW, '[CODE]', 18);
		secretTriggerTxt.setFormat(Paths.font('vcr.ttf'), 18, 0xFFFF7018, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		secretTriggerTxt.scrollFactor.set();
		add(secretTriggerTxt);

		// 일체형 커스텀 3x4 숫자패드 생성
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
		var panelH:Float = 350;
		var px:Float = (FlxG.width - panelW) / 2;
		var py:Float = (FlxG.height - panelH) / 2;

		var bg:FlxSprite = new FlxSprite(px, py).makeGraphic(Std.int(panelW), Std.int(panelH), 0xEE0C0E14);
		bg.scrollFactor.set();
		numpadGroup.add(bg);

		var topBar:FlxSprite = new FlxSprite(px, py).makeGraphic(Std.int(panelW), 4, 0xFFFF7018);
		topBar.scrollFactor.set();
		numpadGroup.add(topBar);

		var promptTxt:FlxText = new FlxText(px, py + 14, panelW, '비밀코드를 입력하십시오...', 20);
		promptTxt.setFormat(Paths.font('NotoSansKR-Medium.otf'), 20, 0xFFFF7018, CENTER);
		promptTxt.scrollFactor.set();
		numpadGroup.add(promptTxt);

		numpadInputTxt = new FlxText(px, py + 48, panelW, '----', 32);
		numpadInputTxt.setFormat(Paths.font('vcr.ttf'), 32, 0xFFFFDD88, CENTER);
		numpadInputTxt.scrollFactor.set();
		numpadGroup.add(numpadInputTxt);

		var btnW:Float = 96;
		var btnH:Float = 52;
		var gapX:Float = 10;
		var gapY:Float = 8;
		var gridX:Float = px + 16;
		var gridY:Float = py + 96;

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
			btnBg.updateHitbox();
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

	function updateNumpadDisplay():Void
	{
		if (numpadInputTxt != null)
		{
			numpadInputTxt.text = secretTyped.length > 0 ? secretTyped : '----';
		}
	}

	function openNumpad():Void
	{
		isNumpadOpen = true;
		secretTyped = '';
		updateNumpadDisplay();
		numpadGroup.visible = true;
		#if TOUCH_CONTROLS_ALLOWED
		if (touchPad != null) { touchPad.visible = false; touchPad.active = false; }
		#end
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
	}

	function closeNumpad():Void
	{
		isNumpadOpen = false;
		secretTyped = '';
		updateNumpadDisplay();
		numpadGroup.visible = false;
		#if TOUCH_CONTROLS_ALLOWED
		if (touchPad != null) { touchPad.visible = true; touchPad.active = true; }
		#end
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
				updateNumpadDisplay();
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
			{
				if (!isNumpadOpen) openNumpad();
				handleSecretDigit(Std.string(k - 48));
			}
			else if (k >= 96 && k <= 105)
			{
				if (!isNumpadOpen) openNumpad();
				handleSecretDigit(Std.string(k - 96));
			}
			else if (k == 8 && secretTyped.length > 0)
			{
				secretTyped = secretTyped.substr(0, secretTyped.length - 1);
				updateNumpadDisplay();
			}

			// 오른쪽 위 [CODE] 트리거 버튼 & 숫자패드 터치 판정
			if (!isNumpadOpen)
			{
				var hitTrigger:Bool = (secretTriggerBtn != null && FlxG.mouse.justPressed && FlxG.mouse.overlaps(secretTriggerBtn));
				#if mobile
				if (!hitTrigger && secretTriggerBtn != null)
				{
					for (t in FlxG.touches.list)
					{
						if (t.justPressed && t.overlaps(secretTriggerBtn))
						{
							hitTrigger = true;
							break;
						}
					}
				}
				#end
				if (hitTrigger)
				{
					openNumpad();
					super.update(elapsed);
					return;
				}
			}
			else
			{
				var pressedBtn:Bool = false;
				for (i in 0...numpadBtns.length)
				{
					var b:FlxSprite = numpadBtns[i];
					var hit:Bool = (FlxG.mouse.justPressed && FlxG.mouse.overlaps(b));
					#if mobile
					if (!hit)
					{
						for (t in FlxG.touches.list)
						{
							if (t.justPressed && t.overlaps(b))
							{
								hit = true;
								break;
							}
						}
					}
					#end
					if (hit)
					{
						handleNumpadTap(numpadLabels[i]);
						pressedBtn = true;
						break;
					}
				}
				if (!pressedBtn && controls.BACK) closeNumpad();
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

			if (controls.ACCEPT || (FlxG.mouse.justPressed && allowMouse))
			{
				FlxG.sound.play(Paths.sound('confirmMenu'));
				selectedSomethin = true;
				FlxG.mouse.visible = false;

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

	function resetSecretInput():Void
	{
		secretTyped = '';
		updateNumpadDisplay();
		FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
	}

	function handleSecretDigit(digit:String):Void
	{
		if (selectedSomethin || secretOn) return;
		secretTyped += digit;
		if (secretTyped.length > 4) secretTyped = secretTyped.substr(secretTyped.length - 4);
		updateNumpadDisplay();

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
