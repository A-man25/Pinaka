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
#pragma once

namespace pke
{
	class PK_API EngineUtils
	{
	public:
		template<typename T>
		static void swap(T& val1, T& val2);


	private:
		template<typename T, typename Compare = std::less<T>>
		static void selectionSort(T* arr, int size, Compare compare = Compare{});

		template<typename T, typename CompareFn = std::less<T>>
		static void selectionSort(std::vector<T>& list, CompareFn comparisonFn = CompareFn{});

		static void bubbleSort(std::vector<int>& list);

		template<typename T, typename ComparisonFn = std::less<T>>
		static void bubbleSort(std::vector<T>&list, ComparisonFn compare = ComparisonFn{});
	};

}