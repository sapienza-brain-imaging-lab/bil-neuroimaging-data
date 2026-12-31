classdef RegressorTable
	properties (Access = public, Dependent)
		name(1,:)		string {mustBeNonzeroLengthText}
		value(:,:)		double
		table
	end
	
	properties (GetAccess = public, SetAccess = private, Dependent)
		numRegressors
	end
	
	properties (GetAccess = public, SetAccess = public, Dependent)
		numObservations		double {mustBeInteger, mustBePositive}
	end
	
	properties (GetAccess = protected, SetAccess = private)
		regressorTable		= table
		numRows				= 0
	end
	
	methods
		function this = RegressorTable (varargin)
			% RegressorTable    Create a regressor table
			%
			%   T = RegressorTable(NAME, VALUE) creates a regressor table for
			%   the regressors specified in NAME, and the values in N-by-M
			%   matrix VALUE, where N is the number of observations and M
			%   is the number of regressors in NAME.
			%
			%   T = RegressorTable(TABLE) creates a regressor table from a
			%   MATLAB table, with observations in rows and regressors in
			%   columns.
			%
			%   T = RegressorTable(FILENAME) loads a regressor table from a
			%   TSV or CSV file.
			
			if nargin
				this = addRegressors(this, varargin{:});
			end
		end
		
		function name = get.name (this)
			name = string(this.regressorTable.Properties.VariableNames);
		end
			
		function this = set.name (this, name)
			n = width(this.regressorTable);
			mustBeLong(name, n);
			assert(length(unique(name)) == n, 'Regressor names must be unique.');
			this.regressorTable.Properties.VariableNames = name;
		end
		
		function value = get.value (this)
			value = table2array(this.regressorTable);
		end
		
		function this = set.value (this, value)
			mustBeSized(value, 2, width(this.regressorTable));
			if this.numRows > 0
				mustBeSized(value, 1, this.numRows);
			end
			this.regressorTable{:,:} = value;
		end
		
		function table = get.table (this)
			table = this.regressorTable;
		end
		
		function this = set.table (this, value)
			this = setRegressorTable(this, value);
		end
		
		function n = get.numRegressors (this)
			n = width(this.regressorTable);
		end
		
		function n = get.numObservations (this)
			if this.numRows == 0
				n = height(this.regressorTable);
			else
				n = this.numRows;
			end
		end

		function this = set.numObservations (this, n)
			if this.numRows == 0
				this.numRows = n;
			elseif n ~= this.numRows
				error('The desired number of frames (%d) conflict with the height of the regressor table (%d).', n, this.numRows);
			end
		end
		
		function this = addRegressors (this, arg)
			arguments
				this(1,1)		ni.glm.fmri.RegressorTable
			end
			
			arguments (Repeating)
				arg
			end
			
			narginchk(2,3);
			switch nargin
				case 2	% addRegressor (this, table | filename)
					this = setRegressorTable(this, arg{1});

				case 3  % addRegressor (this, name, value)
					str = mustBeString(arg{1});
					val = array2table(zeros(size(arg{2},1), length(str)), 'VariableNames', str);
					this = setRegressorTable(val);
			end
		end
		
		function save (this, fileName)
			arguments
				this(1,1)		ni.glm.fmri.RegressorTable
				fileName(1,1)	string
			end

			if isempty(this.regressorTable)
				return;
			end
			[~,~,e] = fileparts(fileName);
			switch e
				case ".tsv"
					options = {'FileType', 'text', 'Delimiter', '\t', 'Encoding', 'UTF-8'};
				case ".csv"
					options = {'Encoding', 'UTF-8'};
				otherwise
					options = {};
			end
			writetable(this.regressorTable, fileName, options{:});
		end
	end
	
	methods (Access = private)
		function this = setRegressorTable (this, regressorTable)
			if ~isempty(regressorTable) && ~istable(regressorTable)
				regressorTable = readRegressorTable(regressorTable);
			end
			if this.numRows > 0
				mustBeSized(regressorTable, 1, this.numRows);
			end
			if isempty(regressorTable)
				this.regressorTable = table; %#ok<CPROPLC> 
				return;
			end
			isNumeric = varfun(@isnumeric, regressorTable, 'OutputFormat', 'uniform');
			this.regressorTable = regressorTable(:, isNumeric);
		end
	end
end

function tableData = readRegressorTable (filename)
	arguments
		filename(1,1)	string {mustBeFile}
	end
	
	[~,~,e] = fileparts(filename);
	switch e
		case '.tsv'
			options = {'FileType', 'text', 'Delimiter', '\t', 'Encoding', 'UTF-8'};
		case '.csv'
			options = {'Encoding', 'UTF-8'};
		otherwise
			options = {};
	end
	try
		tableData = readtable(filename, ...
			'TextType',				'string', ...
			'DatetimeType',			'datetime', ...
			'ReadVariableNames',	true, ...
			'ReadRowNames',			false, ...
			options{:});
	catch
		tableData = [];
	end
end

function mustBeLong(a,dim)
	if length(a) ~= dim
		error('Invalid argument dimensions.')
	end
end

function mustBeSized(a,dim,siz)
	if size(a,dim) ~= siz
		error('Invalid argument dimensions.')
	end
end

function val = mustBeString (val)
	arguments
		val(1,:)	string {mustBeNonzeroLengthText}
	end
end
