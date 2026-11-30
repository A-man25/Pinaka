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

	template<typename T, typename CompareFn>
	void EngineUtils::sort(std::vector<T>& list, CompareFn comparisonFn)
	{
		int size = list.size();
		if (size <= 1)
			return;

		int round = 1;

		while (round < size)
		{
			bool swapped = false;
			for (int i = 0; i < list.size() - round; i++)
			{
				if (comparisonFn(list[i+1], list[i]))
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

	template<typename T>
	void EngineUtils::rotateClockwise(std::vector<T>& list)
	{
		int size = list.size();
		if (!list || size <= 1)
			return;

		int lastElem = list[size - 1];

		for (int i = size - 2; i >= 0; i--)
			list[i + 1] = list[i];
		

		list[0] = lastElem;
	}

	template<typename T>
	void EngineUtils::rotateAnticlockwise(std::vector<T>& list)
	{
		int size = list.size();
		if (size <= 1)
			return;

		T firstElem = list[0];

		for (int i = 1; i < size; i++)
			list[i - 1] = list[i];
	
		list[size-1] = firstElem;
	}

	template<typename T>
	void EngineUtils::rotate(std::vector<T>& list, bool isClockwise)
	{
		if (list.size() <= 1)
			return;

		int size = static_cast<int>(list.size());

		T req_elem = isClockwise ? list[size - 1] : list[0];

		int start_index = isClockwise ? size - 2 : 1;
		int end_index = isClockwise ? -1 : size;

		while (start_index != end_index)
		{
			isClockwise
				? list[start_index + 1] = list[start_index]
				: list[start_index - 1] = list[start_index];

			isClockwise ? start_index-- : start_index++;
		}

		isClockwise ? list[0] = req_elem : list[size - 1] = req_elem;
	}

	template<typename T, typename ComparisonFn>
	bool EngineUtils::binarySearch(const std::vector<T>& list, const T& val, ComparisonFn compare)
	{
		if (list.empty())
			return false;

		int start = 0;
		int end = static_cast<int>(list.size()) - 1;

		while (start <= end)
		{
			int mid = start + (end - start) / 2;

			if (compare(list[mid], val))
				start = mid + 1;

			else if (compare(val, list[mid]))
				end = mid - 1;

			else
				return true;
		}

		return false;
	}

	template<typename T>
	void EngineUtils::reverse(std::vector<T>& list)
	{
		if (list.empty())
			return;

		int start = 0;
		int end = list.size() - 1;

		while (start < end)
		{
			swap<T>(list[start], list[end]);
			start++;
			end--;
		}
	}
}