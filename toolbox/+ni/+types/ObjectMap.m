classdef (HandleCompatible) ObjectMap < matlab.mixin.indexing.RedefinesParen & matlab.mixin.CustomDisplay & matlab.mixin.CustomCompactDisplayProvider
	properties (Access = private)
		className	string {mustBeNonzeroLengthText, mustBeScalarOrEmpty} = string.empty
		scalar(1,1)	logical = false
		key(1,:)	string
		value(1,:)	cell
	end

	methods (Static, Access = public)
		function obj = empty (varargin)
			if nargin > 0
				key = string.empty(varargin{:});
				if ~isequal(size(key), [0, 1])
					error("ObjectMap:MustBeEmptyColumnVector",...
						"The only supported empty size is 0x1.");
				end
			end
				
			obj = ni.types.ObjectMap;
		end
	end

	methods (Access = public)
		function this = ObjectMap (className, arg)
			arguments
				className	string {mustBeNonzeroLengthText, mustBeScalarOrEmpty} = string.empty
				arg.Scalar(1,1)	logical = false
			end

			this.className = className;
			this.scalar = arg.Scalar;
		end

		function key = keys (this)
			key = this.key;
		end

		function value = values (this)
			value = this.value;
		end

		function this = reset (this)
			dkey = this.key;
			this.key(:) = [];
			this.value(:) = [];
			this = objectMapDeleted(this, dkey);
		end

		function varargout = size (this, varargin)
			[varargout{1:nargout}] = size(this.key, varargin{:});
		end

		function C = cat (~, varargin) %#ok<STOUT,VANUS> 
			error("ObjectMap:ConcatenationNotSupported",...
				"Concatenation is not supported.");
		end

		function lastKey = end(~,~,~) %#ok<STOUT> 
			error("ObjectMap:EndNotSupported",...
				"Using end with ObjectMap objects is not supported.");
		end

		function rep = compactRepresentationForSingleLine (this, displayConfiguration, ~)
			persistent example
			if isempty(example)
				example = ni.types.ObjectMap;
				example("example") = 2;
			end
			rep = matlab.display.PlainTextRepresentation(example, customDisplayHeader(this), displayConfiguration);
		end

		function rep = compactRepresentationForColumn(this, displayConfiguration, ~)
			rep = matlab.display.PlainTextRepresentation(this, customDisplayHeader(this), displayConfiguration);
		end
	end

	methods (Access = protected)
		function header = getHeader (this)
			header = sprintf('  %s.\n', customDisplayHeader(this));
		end

		function groups = getPropertyGroups (this)
			if isempty(this)
				groups = matlab.mixin.util.PropertyGroup.empty;
			else
				kv = [num2cell(this.key); this.value];
				groups = matlab.mixin.util.PropertyGroup(struct(kv{:}));
			end
		end

		function varargout = parenReference (this, indexOp)
			[~, keyExists,idx] = findKeys(this, indexOp(1).Indices);

			if ~all(keyExists)
				error("ObjectMap:KeyDoesNotExist",...
					"The requested key does not exist.");
			end

			if numel(indexOp) == 1
				nargoutchk(0,1);
				if isscalar(idx) || (~isempty(this.className) && this.scalar)
					varargout{1} = [this.value{idx}];
				else
					varargout{1} = this.value(idx);
				end
			else
				varargout = cell(size(idx));
				for i=1:length(idx)
					[varargout{i}] = this.value{idx(i)}.(indexOp(2:end));
				end
			end
		end

		function this = parenAssign (this, indexOp, varargin)
			[keyName, keyExists, idx] = findKeys(this, indexOp(1).Indices);

			if numel(indexOp) == 1
				if ~isempty(this.className) && this.scalar
					narginchk(3,3);
					mustBeA(varargin{1}, this.className);
					assert(numel(varargin{1}) == length(idx), 'Matrix dimensions must agree.');
					for i=1:length(idx)
						if keyExists(i)
							this.value{idx(i)} = varargin{1}(i);
						else
							this.key(end+1) = keyName(i);
							this.value{end+1} = varargin{1}(i);
						end
					end
				else
					narginchk(length(idx)+2, length(idx)+2);
					for i=1:length(idx)
						if ~isempty(this.className)
							mustBeA(varargin{i}, this.className);
						end
						if this.scalar
							assert(isscalar(varargin{i}), 'Values must be scalar.');
						end
					end
					for i=1:length(idx)
						if keyExists(i)
							this.value{idx(i)} = varargin{i};
						else
							this.key(end+1) = keyName(i);
							this.value{end+1} = varargin{i};
						end
					end
				end
			else
				if ~all(keyExists)
					error("ObjectMap:MultiLevelAssignKeyDoesNotExist", ...
						"Assignment failed because key %s does not exist",...
						keyName(find(~keyExists,1)));
				end

				for i=1:length(idx)
					val = this.value{idx(i)};
					val.(indexOp(2:end)) = varargin{i};
					this.value{idx(i)} = val;
				end
			end

			this = objectMapChanged(this, keyName);
		end

		function this = parenDelete (this, indexOp)
			[keyName, keyExists, idx] = findKeys(this, indexOp(1).Indices);
			if all(keyExists)
				this.key(idx) = [];
				this.value(idx) = [];
				this = objectMapDeleted(this, keyName);
			else
				error("ObjectMap:DeleteNonExistentKey",...
					"Unable to perform deletion. The key %s does not exist.",...
					indexOp(1).Indices{find(~keyExists,1)});
			end
		end

		function n = parenListLength (this, indexOp, indexingContext)
			[~, keyExists, idx] = findKeys(this, indexOp(1).Indices);
			if ~all(keyExists)
				if indexingContext == matlab.indexing.IndexingContext.Assignment
					error("ObjectMap:MultiLevelAssignKeyDoesNotExist", ...
						"Unable to perform assignment. Key %s does not exist",...
						indexOp(1).Indices{1});
				end
				error("ObjectMap:KeyDoesNotExist",...
					"The requested key does not exist.");
			end
			n = listLength(this.value{idx}, indexOp(2:end), indexingContext);
		end

		function this = objectMapChanged (this, ~)
		end

		function this = objectMapDeleted (this, ~)
		end
	end

	methods (Access = private)
		function [requestedKeys, keyExists, idx] = findKeys (this, requestedKeysCell)
			if numel(requestedKeysCell) == 0
				error("ObjectMap:MustProvideAtLeastOneKey",...
					"At least one key must be provided.");
			end

			if numel(requestedKeysCell) > 1
				error("ObjectMap:MustUseOnlyOneSubscript",...
					"Indexing with more than one subscript not supported.");
			end

			try
				requestedKeys = string(requestedKeysCell{1});
			catch
				error("ObjectMap:InvalidKey","Keys must be strings.");
			end

			if numel(requestedKeys) == 0
				error("ObjectMap:MustProvideAtLeastOneKey",...
					"At least one key must be provided.");
			end

			[keyExists, idx] = ismember(requestedKeys, this.key);
		end

		function header = customDisplayHeader (this)
			header = '<a href="matlab:helpPopup ni.types.ObjectMap" style="font-weight:bold">Map</a>';
			if isempty(this.className)
				str = '';
			else
				str = "of " + this.className;
			end
			n = length(this);
			if n == 1
				k = 'key';
			else
				k = 'keys';
			end
			header = sprintf('%s %s with %d %s', header, str, n, k);
		end
	end
end