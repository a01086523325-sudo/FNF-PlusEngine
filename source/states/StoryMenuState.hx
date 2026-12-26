		var vanillaWeeks:Array<String> = ['tutorial', 'week1', 'week2', 'week3', 'week4', 'week5', 'week6', 'week7', 'weekend1'];
		for (i in 0...WeekData.weeksList.length)
		{
			if (vanillaWeeks.contains(WeekData.weeksList[i].toLowerCase()))
				continue;
			if (weekIsLocked(WeekData.weeksList[i]))
				continue;
