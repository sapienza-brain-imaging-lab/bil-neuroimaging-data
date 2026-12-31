classdef Item < mixin.serializable & mixin.comparable
	properties (Access = public)
		collection(1,1)	string = string(missing)
		name(1,1)		string = string(missing)
	end

	methods
		function this = Item (varargin)
			narginchk(0,2);
			if nargin == 1
				if isa(varargin{1}, 'ni.reference.Item')
					this = varargin{1};
				else
					this = constructItemFromOneString(this, varargin{1});
				end
			elseif nargin == 2
				this = constructItemFromTwoStrings(this, varargin{:});
			end
		end

		function flag = isvalid (this)
			if isempty(this)
				flag = logical.empty;
			else
				flag = strlength([this.collection]) > 0 & strlength([this.name]) > 0;
			end
			flag = reshape(flag, size(flag));
		end

		function disp (this)
			if numel(this) > 1
				Collection = [this.collection]';
				Name = [this.name]';
				disp(table(Collection, Name));
			else
				builtin('disp', this);
			end
		end
	end

	methods (Access = private)
		function this = constructItemFromOneString (this, name)
			arguments
				this(1,1)	ni.reference.Item
				name(:,2)	string {mustBeNonzeroLengthText}
			end

			if isempty(name)
				this(:) = [];
			else
				name(strlength(name) == 0) = string(missing);
				this.collection = name(1,1);
				this.name = name(1,2);
				if size(name,1) > 1
					this = repmat(this, 1, size(name,1));
					for i=2:length(this)
						this(i).collection = name(i,1);
						this(i).name = name(i,2);
					end
				end
			end
		end

		function this = constructItemFromTwoStrings (this, collection, name)
			arguments
				this(1,1)			ni.reference.Item
				collection(1,:)		string = string.empty
				name(1,:)			string = string.empty
			end

			collection(strlength(collection) == 0) = string(missing);
			name(strlength(name) == 0) = string(missing);
			if isempty(collection) || isempty(name)
				this(:) = [];
			else
				if ~isscalar(collection) && ~isscalar(name)
					assert(length(collection) == length(name), 'Matrix dimensions must agree.');
				end
				this(1).collection = collection(1);
				this(1).name = name(1);
				if isscalar(collection)
					collection = repmat(collection, size(name));
				elseif isscalar(name)
					name = repmat(name, size(collection));
				end
				if ~isscalar(collection)
					this(length(name)) = this;
					for i=2:length(this)
						this(i).collection = collection(i);
						this(i).name = name(i);
					end
				end
			end
		end
	end
end
