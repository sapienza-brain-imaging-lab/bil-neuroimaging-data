classdef (HandleCompatible) SetGet
	methods
		function DP = SetGet (varargin)
			DP = constructObject(DP, varargin{:});
		end
	end
	
	methods (Access = public, Sealed)
		function val = get (this, name, default)
			if nargin < 3, default = ''; end
			if isscalar(this)
				if isfield(this, name)
					val = getProperty(this, {name});
					val = val{1};
				else
					val = default;
				end
			else
				val = repmat({default}, size(this));
				for i=1:numel(val)
					if isfield(this(i), name)
						val(i) = getProperty(this(i), {name});
					end
				end
			end
		end
		
		function this = set (this, name, val)
			if iscell(val)
				for i=1:numel(this)
					this(i) = setProperty(this(i), {name}, val(i));
				end
			else
				for i=1:numel(this)
					this(i) = setProperty(this(i), {name}, {val});
				end
			end
		end
	end
	
	methods (Access = protected, Sealed)
		function DP = constructObject (DP, varargin)
			if nargin == 2 && (isstruct(varargin{1}) || isobject(varargin{1})) && isscalar(varargin{1})
				prop = fieldnames(varargin{1});
				val  = cell(size(prop));
				for i=1:length(prop)
					val{i} = varargin{1}.(prop{i});
				end
				DP = setProperty(DP, prop, val);
			elseif mod(nargin,2) == 0
				throwAsCaller(MException('MATLAB:set:BadPVPair1', 'Invalid parameter/value pair arguments'));
			else
				DP = setProperty(DP, varargin(1:2:end), varargin(2:2:end));
			end
		end
	end
	
	methods (Access = protected)
		function val = getProperty (DP, prop)
			val = cellfun(@(x)DP.(x), prop, 'UniformOutput', false);
		end
		
		function DP = setProperty (DP, prop, val)
			for i=1:length(prop)
				DP.(prop{i}) = val{i};
			end
		end
	end
end