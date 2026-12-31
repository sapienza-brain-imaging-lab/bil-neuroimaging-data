classdef DynamicProps < ni.types.internal.SetGet & matlab.mixin.CustomDisplay
	
	properties (Access = private)
		defaultProperty    = string.empty
		propertyName       = string.empty
		propertyValue      = {}
		propertyValidator  = {}
	end
	
	methods
		function DP = DynamicProps (varargin)
			if nargin == 1 && isa(varargin{1}, 'ni.types.internal.DynamicProps')
				DP = varargin{1};
			else
				DP.defaultProperty = string(builtin('properties', DP));
				DP = constructObject(DP, varargin{:});
			end
		end
		
		function P = properties (DP)
			if isscalar(DP)
				if isempty(DP.propertyName)
					P = cellstr(DP.defaultProperty);
				else
					P = cellstr([DP.defaultProperty; DP.propertyName]);
				end
			else
				P = builtin('properties', DP);
			end
		end
		
		function P = fieldnames (DP)
			P = properties(DP);
		end
		
		function N = isfield (DP, fn)
			N  = ismember(string(fn), properties(DP));
		end
		
		function S = struct (DP)
			S = properties(DP)';
			V = cell(length(S), numel(DP));
			if numel(DP)
				for i=1:length(S)
					[V{i,:}] = subsref(DP, struct('type', '.', 'subs', S(i)));
				end
			end
			S = reshape(cell2struct(V, S, 1), size(DP));
		end
		
		function varargout = subsref (DP, subs)
			if ~isempty(DP) && ...
					strcmp(subs(1).type,'.') && ...
					~any(strcmp(subs(1).subs, DP(1).defaultProperty)) && ...
					~any(strcmp(subs(1).subs, methods(DP)))
				varargout = cell(1,numel(DP));
				for i=1:numel(DP)
					varargout(i) = getProperty(DP(i), {subs(1).subs});
				end
				if numel(subs) > 1
					for i=1:numel(DP)
						varargout{i} = subsref(varargout{i}, subs(2:end));
					end
				end
			else
				[varargout{1:nargout}] = builtin('subsref', DP, subs);
			end
		end
		
		function DP = subsasgn (DP, subs, varargin)
			try
				if ~isa(DP, 'ni.types.internal.DynamicProps')
					DP = subsasgn(varargin{1}, subs, varargin{:});
					return
				end
				if ~isempty(DP) && ...
						strcmp(subs(1).type,'.') && ...
						~any(strcmp(subs(1).subs, DP(1).defaultProperty))
					if numel(DP) ~= length(varargin)
						error('MATLAB:needMoreOutputs', ['Insufficient outputs from right hand side ', ...
							'to satisfy comma separated\nlist expansion on left hand side.  ', ...
							'Missing [] are the most likely cause.']);
					end
					for i=1:numel(DP)
						if isscalar(subs)
							v = varargin{i};
						else
							v = subsref(DP(i), subs(1));
							v = subsasgn(v, subs(2:end), varargin{i});
						end
						DP(i) = setProperty(DP(i), {subs(1).subs}, {v});
					end
				elseif length(subs) > 1
					dp = builtin('subsref', DP, subs(1));
					dp = subsasgn(dp, subs(2:end), varargin{:});
					DP = builtin('subsasgn', DP, subs(1), dp);
				else
					DP = builtin('subsasgn', DP, subs, varargin{:});
				end
			catch err
				throwAsCaller(err);
			end
		end
		
		function DP = remove (DP, prop)
			j = ismember(DP.propertyName, string(prop));
			DP.propertyName(j)		= [];
			DP.propertyValue(j)		= [];
			DP.propertyValidator(j)	= [];
		end
		
		function DP = reset (DP)
			DP.propertyName			= string.empty;
			DP.propertyValue		= {};
			DP.propertyValidator	= {};
		end
	end
	
	methods (Access = protected)
		function flag = autoDefine (~)
			flag = false;
		end
		
		function DP = defineProperty (DP, prop, val, validator)
			arguments
				DP(1,1)			ni.types.internal.DynamicProps
				prop(1,1)		string
				val
				validator		function_handle = @noop
			end
			
			DP.propertyName(end+1,1)  = matlab.lang.makeValidName(prop);
			DP.propertyValue{end+1,1} = val;
			if nargin > 3
				DP.propertyValidator{end+1,1} = validator;
			else
				DP.propertyValidator{end+1,1} = [];
			end
		end
		
		function val = getProperty (DP, prop)
			arguments
				DP(1,1)		ni.types.internal.DynamicProps
				prop		string
			end
			
			val = cell(size(prop));
			[ex1,j]	 = ismember(prop(:), DP.propertyName);
			val(ex1) = DP.propertyValue(j(ex1));
			ex2      = ismember(prop(:), DP.defaultProperty);
			for i=find(ex2')
				val{i} = DP.(prop(i));
			end
			j = find(~(ex1 | ex2), 1);
			if ~isempty(j)
				error('MATLAB:nonExistentField', 'Reference to non-existent field ''%s''.', prop{j});
			end
		end
		
		function DP = setProperty (DP, prop, val)
			arguments
				DP(1,1)		ni.types.internal.DynamicProps
				prop		string
				val			cell
			end
			
			for i=1:numel(prop)
				if any(strcmp(prop(i), DP.defaultProperty))
					DP = builtin('subsasgn', DP, struct('type','.','subs',prop(i)), val{i});
				else
					j = prop(i) == DP.propertyName;
					if any(j)
						if isempty(DP.propertyValidator{j})
							DP.propertyValue{j} = val{i};
						else
							try
								DP.propertyValue{j} = DP.propertyValidator{j}(val{i});
							catch err
								throwAsCaller(err);
							end
						end
					elseif autoDefine(DP)
						DP = defineProperty(DP, prop(i), val{i});
					else
						error('MATLAB:nonExistentField', 'Reference to non-existent field ''%s''.', prop{i});
					end
				end
			end
		end
		
		function str = getHeader (DP)
			str = getHeader@matlab.mixin.CustomDisplay(DP);
			if ~isempty(properties(DP))
				str = strrep(str, 'with no properties.', 'with properties:');
			end
		end
		
		function groups = getPropertyGroups (DP)
			if isscalar(DP)
				groups = matlab.mixin.util.PropertyGroup(struct(DP));
			else
				groups = matlab.mixin.util.PropertyGroup(properties(DP));
			end
		end
	end
end

function noop
end

