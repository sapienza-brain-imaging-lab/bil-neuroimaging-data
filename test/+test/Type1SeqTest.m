classdef Type1SeqTest < matlab.unittest.TestCase
	%TYPE1SEQTEST Test the search of counter-balanced sequences
	%
	%    addpath('.../bil-neuroimaging-data/test')
	%    runtests('test.Type1SeqTest')

	properties (TestParameter)
		n = {6, 7, 12, 20}
	end

	methods (Test)
		function balance (this, n)
			s = ni.stats.type1seq(n);
			this.verifyEqual(sort(reshape(s, n, n)), repmat((1:n)', 1, n));
			pairs = accumarray([s([end, 1:end-1])', s'], 1, [n n]);
			this.verifyEqual(pairs, ones(n));
		end

		function bestSequences (this)
			% The lowest criteria in table 2 of Nonyane and Theobald (2007)
			s = ni.stats.type1seq(6, MaxIterations=600, NumLists=2);
			this.verifySize(s, [2 36]);
			for i=1:2
				excess = accumarray([s(i,:)', repmat(1:6, 1, 6)'], 1) - 1;
				this.verifyEqual(sum((excess * (1:6)').^2), 14);
				this.verifyEqual(sum(excess.^2, "all"), 14);
			end
		end
	end
end
