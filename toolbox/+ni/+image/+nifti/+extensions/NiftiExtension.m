classdef NiftiExtension < matlab.mixin.Heterogeneous
	properties (GetAccess = public, SetAccess = protected)
		code(1,1)		string = "UNKNOWN"
	end
	
	properties (GetAccess = protected, SetAccess = private)
		ecode(1,1)		int32
	end
	
	methods (Access = ?ni.image.nifti.NiftiHeader, Static)
		function extension = load (inputStream, esize, ecode)
			extension = findExtension(ecode);
			extension = onLoad(extension, inputStream, esize);
		end
	end
	
	methods (Access = ?ni.image.nifti.NiftiHeader, Sealed)
		function [ecode, buffer] = save (this)
			ecode	= this.ecode;
			buffer	= onSave(this);
		end
	end
	
	methods (Access = protected)
		function this = NiftiExtension (ecode)
			this.ecode = ecode;
		end
	end
	
	methods (Access = protected, Abstract)
		this = onLoad (this, inputStream, extensionSize)
		buffer = onSave (this)
	end
end

function extension = findExtension (ecode)
	persistent extensions
	if isempty(extensions)
		P		= meta.package.fromName('ni.image.nifti.extensions');
		C       = cat(1, P.ClassList);
		valid	= arrayfun(@isAnExtension, C);
		cname	= {C(valid).Name};
		extensions	= cellfun(@feval, cname, 'UniformOutput', false);
		extensions	= [extensions{:}];
	end
	
	extension = extensions([extensions.ecode] == ecode);
	if isempty(extension)
		extension = extensions([extensions.ecode] == -1); % UnsupportedExtension
		extension.ecode = ecode;
	end
end

function flag = isAnExtension (C)
	C = cat(1, C.SuperclassList);
	if isempty(C)
		flag = false;
	else
		flag = any(strcmp({C.Name}, 'ni.image.nifti.extensions.NiftiExtension')) || isAnExtension(C);
	end
end

