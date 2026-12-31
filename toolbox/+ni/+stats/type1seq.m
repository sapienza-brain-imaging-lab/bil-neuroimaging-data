function sequence = type1seq (n, params)
	%TYPE1SEQ     Random search of type 1 sequences with index 1
	%
	%  SEQ = NI.STATS.TYPE1SEQ(N), where N is the number of treatments
	%  (6 <= N <= 34), returns a 1-by-N^2 vector with the index of the
	%  treatment to present at each position. The sequence is made of N
	%  permutations of the treatments. If a trial of the last treatment is
	%  added before the first, each treatment follows each of the N treatments,
	%  itself included, exactly once.
	%
	%  SEQ = NI.STATS.TYPE1SEQ(N, MaxTime=MINUTES) searches for the given time
	%  and returns the best sequence found.
	%
	%  SEQ = NI.STATS.TYPE1SEQ(N, MaxIterations=K) generates K sequences and
	%  returns the best one.
	%
	%  SEQ = NI.STATS.TYPE1SEQ(..., NumLists=S) returns the best S sequences
	%  found, as a S-by-N^2 matrix.
	%
	%  The best sequences are those where the treatments have the smallest
	%  linear trend, and then the most uniform positions within the
	%  permutations: criteria (5) and (4) of the article below.
	%
	%  The sequences, the search by blocks with steps back and the criteria are
	%  described in: Nonyane BAS, Theobald CM (2007). Design sequences for
	%  sensory studies: Achieving balance for carry-over and position effects.
	%  British Journal of Mathematical and Statistical Psychology, 60, 339-349.
	%  https://doi.org/10.1348/000711006X114568
	%  Here the search is random instead of systematic.

	arguments
		n(1,1)						double {mustBeInteger, mustBeGreaterThanOrEqual(n,6), mustBeLessThanOrEqual(n,34)}
		params.MaxTime(1,1)			double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
		params.MaxIterations(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
		params.NumLists(1,1)		double {mustBeInteger, mustBePositive} = 1
	end

	if params.MaxIterations > 0 && params.MaxTime > 0
		error('Specify either MaxTime or MaxIterations, not both.');
	end

	sequence	= zeros(0, n^2);
	iteration	= 0;
	start		= tic;
	while height(sequence) < params.NumLists || iteration < params.MaxIterations || toc(start) < params.MaxTime * 60
		sequence	= unique([sequence; findSequence(n)], "rows");
		iteration	= iteration + 1;
		[~, order]	= sortrows(criteria(sequence, n));
		sequence	= sequence(order(1:min(end, params.NumLists)), :);
	end

	% Assign the treatments to the symbols at random
	for i=1:height(sequence)
		treatment		= randperm(n);
		sequence(i,:)	= treatment(sequence(i,:));
	end
end

function s = findSequence (n)
	% A search that takes too long starts again from another random path
	s = [];
	while isempty(s)
		s = searchSequence(n, 100 * n^2);
	end
end

function s = searchSequence (n, maxSteps)
	% Standard form: the first block is 1:n, preceded by 1. Each block begins
	% with the last symbol of the previous one, and the last symbol is 1.
	numPositions	= n^2;
	s				= [1:n, n, zeros(1, numPositions-n-1)];
	isFree			= true(n);			% pairs of symbols not yet in the sequence
	isFree(sub2ind([n n], [1, 1:n], [1:n, n])) = false;
	isAvailable		= (1:n) ~= n;		% symbols not yet in the current block
	choices			= cell(1, numPositions);
	j				= n+2;
	choices{j}		= findChoices();

	for step=1:maxSteps
		if isempty(choices{j})
			% Go back to the previous choice
			j = j-1;
			if mod(j, n) == 1
				if j == n+1
					break;
				end
				isFree(s(j), s(j)) = true;
				isAvailable(:) = false;
				j = j-1;
			end
			isFree(s(j-1), s(j)) = true;
			isAvailable(s(j)) = true;
		else
			symbol = choices{j}(1);
			choices{j}(1) = [];
			s(j) = symbol;
			if j == numPositions
				return;
			end
			isFree(s(j-1), symbol) = false;
			isAvailable(symbol) = false;
			if mod(j, n) == 0
				% Begin a block with the same symbol
				j = j+1;
				s(j) = symbol;
				isFree(symbol, symbol) = false;
				isAvailable = (1:n) ~= symbol;
			end
			j = j+1;
			choices{j} = findChoices();
		end
	end
	s = [];

	function symbol = findChoices
		symbol = find(isFree(s(j-1),:) & isAvailable);
		if j == numPositions
			symbol = symbol(symbol == 1);
		elseif mod(j, n) == 0
			symbol = symbol(isFree(sub2ind([n n], symbol, symbol)));
		end

		symbol = symbol(randperm(numel(symbol)));
	end
end

function value = criteria (sequence, n)
	% Criteria (5) and (4): lower is better
	value = zeros(height(sequence), 2);
	for i=1:height(sequence)
		position	= repmat(1:n, 1, n);
		excess		= accumarray([sequence(i,:)', position'], 1, [n n]) - 1;
		value(i,:)	= [sum((excess * (1:n)').^2), sum(excess.^2, "all")];
	end
end
