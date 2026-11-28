/*------------------------------------------------------------------------
 * Project     : PinakaEngine
 * File        : EngineUtils.h
 * Description : Utility class
 *
 * Author      : Aman Rajesh Choudhari
 * Created On  : 29/11/2026
 *
 * Copyright (c) 2026 Aman Rajesh Choudhari
 * All rights reserved.
 * ----------------------------------------------------------------------*/
#include <Pinaka/Core/PinakaEngineInc.h>
#include "EngineUtils.h"


namespace pke
{
	template<typename T>
	void EngineUtils::swap(T& val1, T& val2)
	{
		T temp = val1;
		val1 = val2;
		val2 = temp;
	}


	template <typename T, typename Compare>
	void EngineUtils::selectionSort(T * arr, int size, Compare compare)
	{
		for (int i = 0; i < size; i++)
		{
			int min = arr[i];
			int minIndex = i;
			for (int j = i; j < size; j++)
			{
				if (compare(arr[j], min))
				{
					minIndex = j;
				}
			}

			if (minIndex != i)
				swap<T>(arr[i], arr[minIndex]);
		}
	}


	template <typename T, typename CompareFn>
	void EngineUtils::selectionSort(std::vector<T>& list, CompareFn comparisonFn)
	{
		for (int i = 0; i < list.size(); i++)
		{
			int minIndex = i;
			for (int j = i; j < list.size(); j++)
			{
				if (comparisonFn(list[j], list[minIndex]))
					minIndex = j;
			}

			if (i != minIndex)
				swap<T>(list[i], list[minIndex]);
		}
	}


	template<typename T, typename ComparisonFn>
	void EngineUtils::bubbleSort(std::vector<T>& list, ComparisonFn compare)
	{
		int round = 1;

		while (round < list.size())
		{
			bool swapped = false;
			for (int i = 0; i < list.size() - round; i++)
			{
				if (compare(list[i+1], list[i]))
				{
					swap<T>(list[i], list[i + 1]);
					swapped = true;
				}
			}

			if (!swapped)
				break;

			round++;

		}
	}
}