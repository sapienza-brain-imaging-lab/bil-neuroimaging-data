classdef TrialListTest < matlab.unittest.TestCase
	%TRIALLISTTEST Test the creation of trial lists
	%
	%    addpath('.../bil-neuroimaging-data/test')
	%    runtests('test.TrialListTest')

	methods (Test)
		function balancedNumber (this)
			T = ni.glm.fmri.TrialList.balanced(6);
			this.verifyEqual(sort(T.condition), "Condition " + (1:6));
			this.verifyEqual(T.trialsPerCondition, repmat(6, 1, 6));
		end

		function balancedNames (this)
			names = ["a" "b" "c" "d" "e" "f"];
			T = ni.glm.fmri.TrialList.balanced(names, NumLists=2);
			this.verifySize(T, [1 2]);
			this.verifyEqual(sort(T(2).condition), names);
		end
	end
end
