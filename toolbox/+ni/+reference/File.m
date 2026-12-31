classdef (Sealed) File < io.file & matlab.mixin.Copyable
	properties (GetAccess = public, SetAccess = private, Transient, NonCopyable)
		loaded			= false
	end

	properties (Access = private, Transient, NonCopyable)
		contents		= []
	end
	
	methods
		function this = File (data)
			if isa(data, 'ni.image.ImageFile')
				contents = data;
				if isempty(contents)
					data = string.empty;
				else
					data = string([data.file]);
					data = io.abspath(data);
				end
			else
				contents = [];
			end
			this = this@io.file(data);
			if ~isempty(contents)
				for i=1:length(this)
					this(i).loaded = true;
					this(i).contents = data(i);
				end
			end
		end
	end

	methods (Static)
		function this = loadobj (this)
			if isstring(this)
				this = restore(ni.reference.File("file"), this);
			end
		end
	end

	methods (Access = public, Sealed)
		function contents = load (this)
			for i=find(~[this.loaded])
				I = ni.load.image(this(i).fullName);
				if ~isempty(I)
					this(i).contents = I;
				end
				this(i).loaded = true;
			end
			contents = [this.contents];
		end
		
		function flush (this)
			for i=1:numel(this)
				if isfile(this(i).fullName)
					this(i).loaded = false;
					this(i).contents = [];
				end
			end
		end
	end
end
