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

		template<typename T>
		static void rotate(std::vector<T>& list, bool isClockwise);

		template<typename T, typename ComparisonFn = std::less<T>>
		static void sort(std::vector<T>& list, ComparisonFn compare = ComparisonFn{});

		template<typename T, typename ComparisonFn = std::less<T>>
		static bool binarySearch(const std::vector<T>& list, const T& val, ComparisonFn compare = ComparisonFn{});

		template<typename T>
		static void reverse(std::vector<T>& list);

	private:

		template<typename T, typename CompareFn = std::less<T>>
		static void selectionSort(std::vector<T>& list, CompareFn comparisonFn = CompareFn{});

		template<typename T>
		static void rotateClockwise(std::vector<T>& list);

		template<typename T>
		static void rotateAnticlockwise(std::vector<T>& list);
	};

}