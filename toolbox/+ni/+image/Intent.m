classdef Intent < ni.types.internal.DynamicProps

	properties (GetAccess = public, SetAccess = private)
		code
		label
	end
	
	properties (Access = public)
		intent(1,1)  string
	end
	
	methods
		function I = Intent (type)
			I = I@ni.types.internal.DynamicProps;
			if ~nargin
				type = ni.image.IntentType.NONE;
			elseif isa(type, 'ni.image.Intent')
				I = type;
				return;
			else
				type = ni.image.IntentType.get(type);
			end
			I.code  = type;
			I.label = type.label;
			for i=1:length(type.parameter)
				I = defineProperty(I, type.parameter{i}, []);
			end
		end
		
		function val = getParameters (I)
			if isempty(I.code.parameter)
				val = {};
			else
				val = getProperty(I, I.code.parameter);
			end
			val = [val{:}];
		end
		
		function I = setParameters (I, val)
			switch length(I.code.parameter)
				case 1
					I = setProperty(I, I.code.parameter, val(1));
				case 2
					I = setProperty(I, I.code.parameter, val(1:2));
				case 3
					I = setProperty(I, I.code.parameter, val(1:3));
			end
		end
	end
end
