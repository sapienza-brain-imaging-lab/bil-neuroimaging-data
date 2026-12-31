classdef (HandleCompatible) LabelMap < ni.types.Map
	properties (Access = public)
		label(1,:)		ni.types.Label
	end

	methods
		function this = LabelMap (varargin)
			this = this@ni.types.Map(varargin{:});
			if nargin > 1
				[this.label] = deal(ni.types.Label(varargin{2:end}));
			end
		end
	end
end