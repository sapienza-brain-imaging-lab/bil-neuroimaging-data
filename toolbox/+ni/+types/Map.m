classdef (HandleCompatible) Map
	properties (Access = public)
		name(1,1)		string
		metadata(1,1)	ni.types.Metadata
	end

	methods
		function this = Map (name, varargin)
			if nargin && isnumeric(name)
				this(name).name = "";
			elseif nargin
				name = cellstr(name);
				[this(1:length(name)).name] = name{:};
			end
		end
	end
end